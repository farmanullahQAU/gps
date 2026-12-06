import 'dart:convert';
import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables.dart';

part 'student_dao.g.dart';

@DriftAccessor(tables: [
  Students,
  ParentContacts,
  Classes,
  Sections,
  SchoolCalendarHolidays,
  SchoolSettings,
  StudentExtendedInfo,
  TeacherGoshwaraProfiles,
])
class StudentDao extends DatabaseAccessor<AppDatabase> with _$StudentDaoMixin {
  StudentDao(super.db);

  // List active students for a given class and section
  Future<List<Student>> getStudentsForSection({
    required String classId,
    required String sectionId,
    String? schoolId,
    bool includeInactive = false,
  }) {
    var q = select(students)
      ..where((t) =>
          t.classId.equals(classId) &
          t.sectionId.equals(sectionId) &
          t.isDeleted.equals(false));

    if (schoolId != null) {
      q = q..where((t) => t.schoolId.equals(schoolId));
    }

    if (!includeInactive) {
      q = q..where((t) => t.status.equals('active'));
    }

    return (q
          ..orderBy([
            (t) => OrderingTerm(expression: t.rollNumber),
            (t) => OrderingTerm(expression: t.fullName),
          ]))
        .get();
  }

  // Get all students across a school (for school-wide administrative reports)
  Future<List<Student>> getAllStudentsForSchool(String schoolId, {bool activeOnly = true}) {
    var q = select(students)
      ..where((t) => t.schoolId.equals(schoolId) & t.isDeleted.equals(false));
    if (activeOnly) {
      q = q..where((t) => t.status.equals('active'));
    }
    return (q
          ..orderBy([
            (t) => OrderingTerm(expression: t.classId),
            (t) => OrderingTerm(expression: t.rollNumber),
          ]))
        .get();
  }

  // Lookup student by unique QR token (used in continuous scanner)
  Future<Student?> getStudentByQrToken(String token) {
    return (select(students)
          ..where((t) => t.qrToken.equals(token) & t.isDeleted.equals(false)))
        .getSingleOrNull();
  }

  // Check if a scanned QR token belongs to a student's revoked token history
  Future<Student?> findStudentByRevokedQrToken(String token) async {
    final rows = await customSelect(
      'SELECT student_id, previous_qr_tokens_json FROM student_extended_info WHERE previous_qr_tokens_json LIKE ?',
      variables: [Variable.withString('%$token%')],
    ).get();

    for (final r in rows) {
      final raw = r.readNullable<String>('previous_qr_tokens_json') ?? '[]';
      try {
        final list = (jsonDecode(raw) as List).map((e) => e.toString()).toList();
        if (list.contains(token)) {
          final studentId = r.readNullable<String>('student_id');
          if (studentId != null) {
            return (select(students)..where((t) => t.id.equals(studentId))).getSingleOrNull();
          }
        }
      } catch (_) {}
    }
    return null;
  }

  // Search students across class/section or school
  Future<List<Student>> searchStudents({
    required String schoolId,
    String? query,
    String? classId,
    String? sectionId,
    String? statusFilter,
  }) {
    var q = select(students)
      ..where((t) => t.schoolId.equals(schoolId) & t.isDeleted.equals(false));

    if (classId != null && classId.isNotEmpty) {
      q = q..where((t) => t.classId.equals(classId));
    }
    if (sectionId != null && sectionId.isNotEmpty) {
      q = q..where((t) => t.sectionId.equals(sectionId));
    }
    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
      if (statusFilter == 'slc_issued') {
        q = q..where((t) => t.status.isIn(const ['transferred', 'graduated']));
      } else {
        q = q..where((t) => t.status.equals(statusFilter));
      }
    }
    if (query != null && query.trim().isNotEmpty) {
      final term = '%${query.trim()}%';
      q = q..where((t) =>
          t.fullName.like(term) |
          t.admissionNumber.like(term) |
          t.rollNumber.like(term) |
          t.fatherOrGuardianName.like(term));
    }

    return (q
          ..orderBy([
            (t) => OrderingTerm(expression: t.rollNumber),
            (t) => OrderingTerm(expression: t.fullName),
          ]))
        .get();
  }

  /// Paginated, naturally sorted (ascending numeric Admission Number) Dakhil Kharij query
  /// supporting thousands of students with instant SQLite search and status filtering.
  Future<List<Student>> getDakhilKharijPage({
    required String schoolId,
    String? query,
    String? statusFilter,
    String? classId,
    int limit = 30,
    int offset = 0,
  }) async {
    final whereClauses = <String>['s.school_id = ?', 's.is_deleted = 0'];
    final vars = <Variable<Object>>[Variable.withString(schoolId)];

    if (classId != null && classId.isNotEmpty && classId != 'all') {
      whereClauses.add('s.class_id = ?');
      vars.add(Variable.withString(classId));
    }

    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
      if (statusFilter == 'slc_issued') {
        whereClauses.add("s.status IN ('transferred', 'graduated')");
      } else {
        whereClauses.add('s.status = ?');
        vars.add(Variable.withString(statusFilter));
      }
    }

    if (query != null && query.trim().isNotEmpty) {
      final term = '%${query.trim()}%';
      whereClauses.add(
        '(s.admission_number LIKE ? OR s.full_name LIKE ? OR s.father_or_guardian_name LIKE ? OR COALESCE(s.student_cnic, \'\') LIKE ? OR COALESCE(e.slc_number, \'\') LIKE ?)',
      );
      vars.addAll([
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
      ]);
    }

    vars.add(Variable.withInt(limit));
    vars.add(Variable.withInt(offset));

    final rows = await customSelect(
      '''
      SELECT s.* FROM students s
      LEFT JOIN student_extended_info e ON e.student_id = s.id
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY CAST(s.admission_number AS INTEGER) ASC, s.admission_number ASC
      LIMIT ? OFFSET ?
      ''',
      variables: vars,
      readsFrom: {students, studentExtendedInfo},
    ).get();

    return rows.map((r) => students.map(r.data)).toList();
  }

  /// Fast SQLite aggregate counts for Dakhil Kharij Register KPIs & pagination total.
  Future<({int total, int active, int slcIssued, int struckOff, int filtered})> getDakhilKharijCounts({
    required String schoolId,
    String? query,
    String? statusFilter,
    String? classId,
  }) async {
    final baseRow = await customSelect(
      '''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS active,
        SUM(CASE WHEN status IN ('transferred', 'graduated') THEN 1 ELSE 0 END) AS slc_issued,
        SUM(CASE WHEN status = 'inactive' THEN 1 ELSE 0 END) AS struck_off
      FROM students
      WHERE school_id = ? AND is_deleted = 0
      ''',
      variables: [Variable.withString(schoolId)],
      readsFrom: {students},
    ).getSingle();

    final whereClauses = <String>['s.school_id = ?', 's.is_deleted = 0'];
    final vars = <Variable<Object>>[Variable.withString(schoolId)];

    if (classId != null && classId.isNotEmpty && classId != 'all') {
      whereClauses.add('s.class_id = ?');
      vars.add(Variable.withString(classId));
    }

    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
      if (statusFilter == 'slc_issued') {
        whereClauses.add("s.status IN ('transferred', 'graduated')");
      } else {
        whereClauses.add('s.status = ?');
        vars.add(Variable.withString(statusFilter));
      }
    }

    if (query != null && query.trim().isNotEmpty) {
      final term = '%${query.trim()}%';
      whereClauses.add(
        '(s.admission_number LIKE ? OR s.full_name LIKE ? OR s.father_or_guardian_name LIKE ? OR COALESCE(s.student_cnic, \'\') LIKE ? OR COALESCE(e.slc_number, \'\') LIKE ?)',
      );
      vars.addAll([
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
        Variable.withString(term),
      ]);
    }

    final filteredRow = await customSelect(
      '''
      SELECT COUNT(*) AS cnt FROM students s
      LEFT JOIN student_extended_info e ON e.student_id = s.id
      WHERE ${whereClauses.join(' AND ')}
      ''',
      variables: vars,
      readsFrom: {students, studentExtendedInfo},
    ).getSingle();

    return (
      total: baseRow.readNullable<int>('total') ?? 0,
      active: baseRow.readNullable<int>('active') ?? 0,
      slcIssued: baseRow.readNullable<int>('slc_issued') ?? 0,
      struckOff: baseRow.readNullable<int>('struck_off') ?? 0,
      filtered: filteredRow.readNullable<int>('cnt') ?? 0,
    );
  }

  // Get parent contact for a student
  Future<ParentContact?> getParentContact(String studentId) {
    return (select(parentContacts)
          ..where((t) => t.studentId.equals(studentId)))
        .getSingleOrNull();
  }

  // Get holidays for a date range
  Future<List<SchoolCalendarHoliday>> getHolidays({
    required String schoolId,
    required String startDate,
    required String endDate,
  }) {
    return (select(schoolCalendarHolidays)
          ..where((t) =>
              t.schoolId.equals(schoolId) &
              t.date.isBiggerOrEqualValue(startDate) &
              t.date.isSmallerOrEqualValue(endDate) &
              t.isInstructionalDay.equals(false))
          ..orderBy([(t) => OrderingTerm(expression: t.date)]))
        .get();
  }

  // Batch-load KPK extended info for a list of students in a single query
  Future<Map<String, StudentExtendedInfoModel>> getExtendedInfoMap(List<String> studentIds) async {
    if (studentIds.isEmpty) return {};
    final entries = await (select(studentExtendedInfo)
          ..where((t) => t.studentId.isIn(studentIds)))
        .get();
    final map = <String, StudentExtendedInfoModel>{};
    for (final entry in entries) {
      List<String> parsedTokens = [];
      try {
        parsedTokens = (jsonDecode(entry.previousQrTokensJson) as List).map((e) => e.toString()).toList();
      } catch (_) {}
      map[entry.studentId] = StudentExtendedInfoModel(
        studentId: entry.studentId,
        studentBForm: entry.studentBForm,
        fatherCnic: entry.fatherCnic,
        motherName: entry.motherName,
        domicileDistrict: entry.domicileDistrict,
        leavingDate: entry.leavingDate,
        leavingReason: entry.leavingReason,
        slcNumber: entry.slcNumber,
        freeBooksIssued: entry.freeBooksIssued == 1,
        isVaccinated: entry.isVaccinated == 1,
        vaccineFirstDoseDate: entry.vaccineFirstDoseDate,
        vaccineSecondDoseDate: entry.vaccineSecondDoseDate,
        revokedQrTokens: parsedTokens,
        updatedAt: entry.updatedAt,
        revision: entry.revision,
      );
    }
    return map;
  }

  // Get KPK extended info for a student
  Future<StudentExtendedInfoModel> getExtendedInfo(String studentId) async {
    final entry = await (select(studentExtendedInfo)..where((t) => t.studentId.equals(studentId))).getSingleOrNull();
    if (entry == null) {
      return StudentExtendedInfoModel(studentId: studentId);
    }
    List<String> parsedTokens = [];
    try {
      parsedTokens = (jsonDecode(entry.previousQrTokensJson) as List).map((e) => e.toString()).toList();
    } catch (_) {}

    return StudentExtendedInfoModel(
      studentId: entry.studentId,
      studentBForm: entry.studentBForm,
      fatherCnic: entry.fatherCnic,
      motherName: entry.motherName,
      domicileDistrict: entry.domicileDistrict,
      leavingDate: entry.leavingDate,
      leavingReason: entry.leavingReason,
      slcNumber: entry.slcNumber,
      freeBooksIssued: entry.freeBooksIssued == 1,
      isVaccinated: entry.isVaccinated == 1,
      vaccineFirstDoseDate: entry.vaccineFirstDoseDate,
      vaccineSecondDoseDate: entry.vaccineSecondDoseDate,
      revokedQrTokens: parsedTokens,
      updatedAt: entry.updatedAt,
      revision: entry.revision,
    );
  }

  // Upsert KPK extended info for a student
  Future<void> upsertExtendedInfo(StudentExtendedInfoModel info) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await into(studentExtendedInfo).insertOnConflictUpdate(
      StudentExtendedInfoCompanion.insert(
        studentId: info.studentId,
        studentBForm: Value(info.studentBForm),
        fatherCnic: Value(info.fatherCnic),
        motherName: Value(info.motherName),
        domicileDistrict: Value(info.domicileDistrict),
        leavingDate: Value(info.leavingDate),
        leavingReason: Value(info.leavingReason),
        slcNumber: Value(info.slcNumber),
        freeBooksIssued: Value(info.freeBooksIssued ? 1 : 0),
        isVaccinated: Value(info.isVaccinated ? 1 : 0),
        vaccineFirstDoseDate: Value(info.vaccineFirstDoseDate),
        vaccineSecondDoseDate: Value(info.vaccineSecondDoseDate),
        previousQrTokensJson: Value(jsonEncode(info.revokedQrTokens)),
        updatedAt: Value(now),
        revision: Value(info.revision),
      ),
    );
  }

  // Get KPK school settings
  Future<SchoolSettingsModel> getSchoolSettings(String schoolId) async {
    final entry = await (select(schoolSettings)..where((t) => t.schoolId.equals(schoolId))).getSingleOrNull();
    if (entry == null) {
      return SchoolSettingsModel(schoolId: schoolId);
    }
    return SchoolSettingsModel(
      schoolId: entry.schoolId,
      schoolType: entry.schoolType,
      district: entry.district,
      tehsil: entry.tehsil,
      circleOffice: entry.circleOffice,
      unionCouncil: entry.unionCouncil,
      climateZone: entry.climateZone,
      openingTime: entry.openingTime,
      closingTime: entry.closingTime,
      lateCutoffTime: entry.lateCutoffTime,
      headTeacherName: entry.headTeacherName,
      deoName: entry.deoName,
      circleSdeoName: entry.circleSdeoName,
      centerInchargeName: entry.centerInchargeName,
      goshwaraNo: entry.goshwaraNo,
      naConstituency: entry.naConstituency,
      pkConstituency: entry.pkConstituency,
      ltrcCenter: entry.ltrcCenter,
      sanctionedPostsPsht: entry.sanctionedPostsPsht,
      sanctionedPostsSpst: entry.sanctionedPostsSpst,
      sanctionedPostsPst: entry.sanctionedPostsPst,
      vacantPostsPst: entry.vacantPostsPst,
      vacantPostsChowkidar: entry.vacantPostsChowkidar,
      classroomsInstructional: entry.classroomsInstructional,
      classroomsNonInstructional: entry.classroomsNonInstructional,
      establishmentYear: entry.establishmentYear,
      constructionYear: entry.constructionYear,
      facilityElectricity: entry.facilityElectricity == 1,
      facilityElectricityMeter: entry.facilityElectricityMeter == 1,
      facilityElectricityFitting: entry.facilityElectricityFitting == 1,
      facilityWaterPipe: entry.facilityWaterPipe == 1,
      facilityWaterBore: entry.facilityWaterBore == 1,
      facilityWaterWell: entry.facilityWaterWell == 1,
      facilitySolar: entry.facilitySolar == 1,
      facilityBoundaryWall: entry.facilityBoundaryWall == 1,
      facilityPlayArea: entry.facilityPlayArea == 1,
      facilityOffice: entry.facilityOffice == 1,
      facilityStore: entry.facilityStore == 1,
      facilityToiletCount: entry.facilityToiletCount,
      ptcChairmanName: entry.ptcChairmanName,
      ptcBankName: entry.ptcBankName,
      ptcAccountNo: entry.ptcAccountNo,
      ptcSanctionDate: entry.ptcSanctionDate,
      fundTotalBudget: entry.fundTotalBudget,
      fundTotalSpent: entry.fundTotalSpent,
      constructionFundRoom: entry.constructionFundRoom,
      constructionFundBoundaryWall: entry.constructionFundBoundaryWall,
      constructionFundGroupLatrine: entry.constructionFundGroupLatrine,
      constructionFundWaterSupply: entry.constructionFundWaterSupply,
      constructionFundElectricity: entry.constructionFundElectricity,
      workingDaysCsv: entry.workingDaysCsv,
      updatedAt: entry.updatedAt,
      revision: entry.revision,
    );
  }

  // Upsert KPK school settings
  Future<void> upsertSchoolSettings(SchoolSettingsModel settings) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await into(schoolSettings).insertOnConflictUpdate(
      SchoolSettingsCompanion.insert(
        schoolId: settings.schoolId,
        schoolType: Value(settings.schoolType),
        district: Value(settings.district),
        tehsil: Value(settings.tehsil),
        circleOffice: Value(settings.circleOffice),
        unionCouncil: Value(settings.unionCouncil),
        climateZone: Value(settings.climateZone),
        openingTime: Value(settings.openingTime),
        closingTime: Value(settings.closingTime),
        lateCutoffTime: Value(settings.lateCutoffTime),
        headTeacherName: Value(settings.headTeacherName),
        deoName: Value(settings.deoName),
        circleSdeoName: Value(settings.circleSdeoName),
        centerInchargeName: Value(settings.centerInchargeName),
        goshwaraNo: Value(settings.goshwaraNo),
        naConstituency: Value(settings.naConstituency),
        pkConstituency: Value(settings.pkConstituency),
        ltrcCenter: Value(settings.ltrcCenter),
        sanctionedPostsPsht: Value(settings.sanctionedPostsPsht),
        sanctionedPostsSpst: Value(settings.sanctionedPostsSpst),
        sanctionedPostsPst: Value(settings.sanctionedPostsPst),
        vacantPostsPst: Value(settings.vacantPostsPst),
        vacantPostsChowkidar: Value(settings.vacantPostsChowkidar),
        classroomsInstructional: Value(settings.classroomsInstructional),
        classroomsNonInstructional: Value(settings.classroomsNonInstructional),
        establishmentYear: Value(settings.establishmentYear),
        constructionYear: Value(settings.constructionYear),
        facilityElectricity: Value(settings.facilityElectricity ? 1 : 0),
        facilityElectricityMeter: Value(settings.facilityElectricityMeter ? 1 : 0),
        facilityElectricityFitting: Value(settings.facilityElectricityFitting ? 1 : 0),
        facilityWaterPipe: Value(settings.facilityWaterPipe ? 1 : 0),
        facilityWaterBore: Value(settings.facilityWaterBore ? 1 : 0),
        facilityWaterWell: Value(settings.facilityWaterWell ? 1 : 0),
        facilitySolar: Value(settings.facilitySolar ? 1 : 0),
        facilityBoundaryWall: Value(settings.facilityBoundaryWall ? 1 : 0),
        facilityPlayArea: Value(settings.facilityPlayArea ? 1 : 0),
        facilityOffice: Value(settings.facilityOffice ? 1 : 0),
        facilityStore: Value(settings.facilityStore ? 1 : 0),
        facilityToiletCount: Value(settings.facilityToiletCount),
        ptcChairmanName: Value(settings.ptcChairmanName),
        ptcBankName: Value(settings.ptcBankName),
        ptcAccountNo: Value(settings.ptcAccountNo),
        ptcSanctionDate: Value(settings.ptcSanctionDate),
        fundTotalBudget: Value(settings.fundTotalBudget),
        fundTotalSpent: Value(settings.fundTotalSpent),
        constructionFundRoom: Value(settings.constructionFundRoom),
        constructionFundBoundaryWall: Value(settings.constructionFundBoundaryWall),
        constructionFundGroupLatrine: Value(settings.constructionFundGroupLatrine),
        constructionFundWaterSupply: Value(settings.constructionFundWaterSupply),
        constructionFundElectricity: Value(settings.constructionFundElectricity),
        workingDaysCsv: Value(settings.workingDaysCsv),
        updatedAt: Value(now),
        revision: Value(settings.revision),
      ),
    );
  }

  // Get Teacher Goshwara Profile
  Future<TeacherGoshwaraProfile> getTeacherGoshwaraProfile(String userId) async {
    final rows = await customSelect(
      'SELECT * FROM teacher_goshwara_profiles WHERE user_id = ? LIMIT 1',
      variables: [Variable.withString(userId)],
    ).get();
    if (rows.isEmpty) {
      return TeacherGoshwaraProfile(userId: userId);
    }
    return TeacherGoshwaraProfile.fromRow(rows.first);
  }

  // Upsert Teacher Goshwara Profile
  Future<void> upsertTeacherGoshwaraProfile(TeacherGoshwaraProfile profile) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customStatement(
      '''
      INSERT INTO teacher_goshwara_profiles
        (user_id, father_name, personal_no, dob, academic_qualification, professional_qualification,
         appointment_date, transfer_in_date, current_bps, bps_award_date, basic_pay,
         village, union_council, district, employment_type, is_teaching, updated_at, revision)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(user_id) DO UPDATE SET
        father_name = excluded.father_name,
        personal_no = excluded.personal_no,
        dob = excluded.dob,
        academic_qualification = excluded.academic_qualification,
        professional_qualification = excluded.professional_qualification,
        appointment_date = excluded.appointment_date,
        transfer_in_date = excluded.transfer_in_date,
        current_bps = excluded.current_bps,
        bps_award_date = excluded.bps_award_date,
        basic_pay = excluded.basic_pay,
        village = excluded.village,
        union_council = excluded.union_council,
        district = excluded.district,
        employment_type = excluded.employment_type,
        is_teaching = excluded.is_teaching,
        updated_at = excluded.updated_at,
        revision = excluded.revision
      ''',
      [
        profile.userId,
        profile.fatherName,
        profile.personalNo,
        profile.dob,
        profile.academicQualification,
        profile.professionalQualification,
        profile.appointmentDate,
        profile.transferInDate,
        profile.currentBps,
        profile.bpsAwardDate,
        profile.basicPay,
        profile.village,
        profile.unionCouncil,
        profile.district,
        profile.employmentType,
        profile.isTeaching ? 1 : 0,
        now,
        profile.revision,
      ],
    );
  }
}
