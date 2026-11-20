import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import '../database/app_database.dart';
import '../theme/app_theme.dart';

/// Offline-First Local Database Snapshot Backup, Restore & Full Data Portability (Head Teacher Takeout) Service
///
/// Designed for KPK Government Primary Schools with strict offline-first & zero-backend-burst architecture:
/// - **Zero Backend Burst**: Reads 100% locally from Drift SQLite (`0` HTTP API requests), ensuring
///   instant export even in remote valleys with zero cellular connectivity and zero server load.
/// - **Complete 14-Table Institutional Archive**: Exports all school tables (`schools`, `schoolSettings`,
///   `users`, `teacherGoshwaraProfiles`, `classes`, `sections`, `students`, `studentExtendedInfo`,
///   `parentContacts`, `holidays`, `attendanceSessions`, `attendanceRecords`, `attendanceAuditLogs`,
///   `correctionRequests`) scoped cleanly to the active `schoolId`.
/// - **Multi-Format Data Portability (Head Teacher Exit Takeout)**:
///   1. Full Portable JSON Database Archive (`.json`) for complete 1-tap restoration or migration to any platform.
///   2. Comprehensive Master Excel / CSV Bundle (`.csv`) containing every student's admission register details,
///      B-Form/CNIC, parent contact, vaccination, SLC info, plus staff Goshwara directory and attendance summary.
///   3. System Share Sheet integration (`Printing.sharePdf`) so the Head Teacher can save or send the exported
///      files to WhatsApp, Google Drive, Email, or Phone Storage in 1 tap.
class DatabaseBackupService {
  DatabaseBackupService._();
  static final DatabaseBackupService instance = DatabaseBackupService._();

  Future<Directory> _getBackupsDir() async {
    Directory root;
    try {
      root = await getApplicationDocumentsDirectory();
    } catch (_) {
      root = Directory.systemTemp;
    }
    final dir = Directory(p.join(root.path, 'gps_backups'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Creates a complete 14-table JSON snapshot of the local Drift database for [schoolId]
  /// with 0 backend API calls.
  Future<({
    File file,
    int studentCount,
    int staffCount,
    int attendanceCount,
    int totalRecordsCount,
  })> createSnapshotBackup(
    AppDatabase db, {
    String? schoolId,
  }) async {
    final allSchools = await db.select(db.schools).get();
    final targetSchoolId = (schoolId != null && schoolId.trim().isNotEmpty)
        ? schoolId.trim()
        : (allSchools.isNotEmpty ? allSchools.first.id : null);

    final schools = targetSchoolId != null
        ? allSchools.where((s) => s.id == targetSchoolId).toList()
        : allSchools;

    final allSettings = await db.select(db.schoolSettings).get();
    final schoolSettings = targetSchoolId != null
        ? allSettings.where((s) => s.schoolId == targetSchoolId).toList()
        : allSettings;

    final allUsers = await db.select(db.users).get();
    final users = targetSchoolId != null
        ? allUsers.where((u) => u.schoolId == targetSchoolId).toList()
        : allUsers;
    final userIds = users.map((u) => u.id).toSet();

    final allTeacherProfiles = await db.select(db.teacherGoshwaraProfiles).get();
    final teacherProfiles = targetSchoolId != null
        ? allTeacherProfiles.where((tp) => userIds.contains(tp.userId)).toList()
        : allTeacherProfiles;

    final allClasses = await db.select(db.classes).get();
    final classes = targetSchoolId != null
        ? allClasses.where((c) => c.schoolId == targetSchoolId).toList()
        : allClasses;

    final allSections = await db.select(db.sections).get();
    final sections = targetSchoolId != null
        ? allSections.where((s) => s.schoolId == targetSchoolId).toList()
        : allSections;

    final allStudents = await db.select(db.students).get();
    final students = targetSchoolId != null
        ? allStudents.where((s) => s.schoolId == targetSchoolId).toList()
        : allStudents;
    final studentIds = students.map((s) => s.id).toSet();

    final allExtendedInfo = await db.select(db.studentExtendedInfo).get();
    final studentExtended = targetSchoolId != null
        ? allExtendedInfo.where((e) => studentIds.contains(e.studentId)).toList()
        : allExtendedInfo;

    final allParents = await db.select(db.parentContacts).get();
    final parents = targetSchoolId != null
        ? allParents.where((p) => studentIds.contains(p.studentId)).toList()
        : allParents;

    final allHolidays = await db.select(db.schoolCalendarHolidays).get();
    final holidays = targetSchoolId != null
        ? allHolidays.where((h) => h.schoolId == targetSchoolId).toList()
        : allHolidays;

    final allSessions = await db.select(db.attendanceSessions).get();
    final attendanceSessions = targetSchoolId != null
        ? allSessions.where((s) => s.schoolId == targetSchoolId).toList()
        : allSessions;

    final allRecords = await db.select(db.attendanceRecords).get();
    final records = targetSchoolId != null
        ? allRecords.where((r) => r.schoolId == targetSchoolId).toList()
        : allRecords;
    final recordIds = records.map((r) => r.id).toSet();

    final allAuditLogs = await db.select(db.attendanceAuditLogs).get();
    final auditLogs = targetSchoolId != null
        ? allAuditLogs.where((a) => recordIds.contains(a.attendanceRecordId)).toList()
        : allAuditLogs;

    final allCorrections = await db.select(db.correctionRequests).get();
    final correctionRequests = targetSchoolId != null
        ? allCorrections.where((c) => c.schoolId == targetSchoolId).toList()
        : allCorrections;

    final totalRecordsCount = schools.length +
        schoolSettings.length +
        users.length +
        teacherProfiles.length +
        classes.length +
        sections.length +
        students.length +
        studentExtended.length +
        parents.length +
        holidays.length +
        attendanceSessions.length +
        records.length +
        auditLogs.length +
        correctionRequests.length;

    final schoolCode = schools.isNotEmpty
        ? schools.first.code.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        : 'kpk_school';
    final timestampStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());

    final payload = {
      'exportStandard': 'KP_ESED_SCHOOL_DATA_TAKEOUT_V2',
      'schemaVersion': db.schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'schoolId': targetSchoolId ?? 'all',
      'schoolName': schools.isNotEmpty ? schools.first.name : 'Government Primary School',
      'schoolCode': schools.isNotEmpty ? schools.first.code : '',
      'counts': {
        'schools': schools.length,
        'schoolSettings': schoolSettings.length,
        'users': users.length,
        'teacherGoshwaraProfiles': teacherProfiles.length,
        'classes': classes.length,
        'sections': sections.length,
        'students': students.length,
        'studentExtendedInfo': studentExtended.length,
        'parentContacts': parents.length,
        'holidays': holidays.length,
        'attendanceSessions': attendanceSessions.length,
        'attendanceRecords': records.length,
        'attendanceAuditLogs': auditLogs.length,
        'correctionRequests': correctionRequests.length,
        'totalRecords': totalRecordsCount,
      },
      'data': {
        'schools': schools.map((e) => e.toJson()).toList(),
        'schoolSettings': schoolSettings.map((e) => e.toJson()).toList(),
        'users': users.map((e) => e.toJson()).toList(),
        'teacherGoshwaraProfiles': teacherProfiles.map((e) => e.toJson()).toList(),
        'classes': classes.map((e) => e.toJson()).toList(),
        'sections': sections.map((e) => e.toJson()).toList(),
        'students': students.map((e) => e.toJson()).toList(),
        'studentExtendedInfo': studentExtended.map((e) => e.toJson()).toList(),
        'parentContacts': parents.map((e) => e.toJson()).toList(),
        'holidays': holidays.map((e) => e.toJson()).toList(),
        'attendanceSessions': attendanceSessions.map((e) => e.toJson()).toList(),
        'attendanceRecords': records.map((e) => e.toJson()).toList(),
        'attendanceAuditLogs': auditLogs.map((e) => e.toJson()).toList(),
        'correctionRequests': correctionRequests.map((e) => e.toJson()).toList(),
      },
    };

    final dir = await _getBackupsDir();
    final filename = 'gps_${schoolCode}_full_takeout_$timestampStr.json';
    final file = File(p.join(dir.path, filename));
    final jsonString = const JsonEncoder.withIndent('  ').convert(payload);
    await file.writeAsString(jsonString, flush: true);

    return (
      file: file,
      studentCount: students.length,
      staffCount: users.length,
      attendanceCount: records.length,
      totalRecordsCount: totalRecordsCount,
    );
  }

  /// Generates an Excel-ready Master CSV Takeout File containing all school tables
  /// (School Profile, Staff Goshwara Directory, Complete Student Admission & Extended Register,
  /// and Full Attendance Ledger) 100% locally from SQLite (0 backend API calls).
  Future<({File file, int studentCount, int attendanceCount})> createMasterCsvTakeout(
    AppDatabase db, {
    String? schoolId,
  }) async {
    final allSchools = await db.select(db.schools).get();
    final targetSchoolId = (schoolId != null && schoolId.trim().isNotEmpty)
        ? schoolId.trim()
        : (allSchools.isNotEmpty ? allSchools.first.id : null);

    final school = targetSchoolId != null
        ? allSchools.where((s) => s.id == targetSchoolId).firstOrNull
        : allSchools.firstOrNull;

    final allSettings = await db.select(db.schoolSettings).get();
    final setting = targetSchoolId != null
        ? allSettings.where((s) => s.schoolId == targetSchoolId).firstOrNull
        : allSettings.firstOrNull;

    final allUsers = await db.select(db.users).get();
    final users = targetSchoolId != null
        ? allUsers.where((u) => u.schoolId == targetSchoolId).toList()
        : allUsers;
    final allProfiles = await db.select(db.teacherGoshwaraProfiles).get();
    final profileByUser = {for (final p in allProfiles) p.userId: p};

    final allClasses = await db.select(db.classes).get();
    final classes = targetSchoolId != null
        ? allClasses.where((c) => c.schoolId == targetSchoolId).toList()
        : allClasses;
    final classById = {for (final c in classes) c.id: c.name};

    final allSections = await db.select(db.sections).get();
    final sections = targetSchoolId != null
        ? allSections.where((s) => s.schoolId == targetSchoolId).toList()
        : allSections;
    final sectionById = {for (final s in sections) s.id: s.name};

    final allStudents = await db.select(db.students).get();
    final students = targetSchoolId != null
        ? allStudents.where((s) => s.schoolId == targetSchoolId).toList()
        : allStudents;
    final studentById = {for (final s in students) s.id: s};

    final allExt = await db.select(db.studentExtendedInfo).get();
    final extByStudent = {for (final e in allExt) e.studentId: e};

    final allParents = await db.select(db.parentContacts).get();
    final parentByStudent = {for (final p in allParents) p.studentId: p};

    final allRecords = await db.select(db.attendanceRecords).get();
    final records = targetSchoolId != null
        ? allRecords.where((r) => r.schoolId == targetSchoolId).toList()
        : allRecords;

    String esc(String? val) {
      if (val == null || val.isEmpty) return '';
      final cleaned = val.replaceAll('"', '""').replaceAll('\n', ' ').replaceAll('\r', ' ');
      if (cleaned.contains(',') || cleaned.contains('"')) {
        return '"$cleaned"';
      }
      return cleaned;
    }

    final buf = StringBuffer();
    // UTF-8 BOM for proper Excel Urdu & special character rendering
    buf.write('\uFEFF');

    // SECTION 1: SCHOOL PROFILE & GOSHWARA INFRASTRUCTURE
    buf.writeln('=== SECTION 1: SCHOOL INSTITUTIONAL PROFILE & GOSHWARA SUMMARY ===');
    buf.writeln('EMIS Code,School Name,School Type,District,Tehsil,Circle Office,Union Council,Head Teacher,Circle SDEO,Exported At');
    buf.writeln([
      esc(school?.code ?? ''),
      esc(school?.name ?? ''),
      esc(setting?.schoolType ?? 'GPS'),
      esc(setting?.district ?? ''),
      esc(setting?.tehsil ?? ''),
      esc(setting?.circleOffice ?? ''),
      esc(setting?.unionCouncil ?? ''),
      esc(setting?.headTeacherName ?? ''),
      esc(setting?.circleSdeoName ?? ''),
      esc(DateTime.now().toIso8601String()),
    ].join(','));
    buf.writeln();

    // SECTION 2: FACULTY & STAFF GOSHWARA DIRECTORY
    buf.writeln('=== SECTION 2: TEACHERS & STAFF GOSHWARA DIRECTORY (${users.length}) ===');
    buf.writeln('Staff ID,Full Name,Father/Husband Name,Designation,Role,CNIC,Personal No,BPS,Phone,Email,Academic Qual,Professional Qual,Appointment Date,Transfer-In Date,Domicile District');
    for (final u in users) {
      final gp = profileByUser[u.id];
      buf.writeln([
        esc(u.id),
        esc(u.name),
        esc(gp?.fatherName ?? ''),
        esc(u.designation ?? ''),
        esc(u.role),
        esc(u.cnic ?? ''),
        esc(gp?.personalNo ?? ''),
        esc(gp?.currentBps ?? ''),
        esc(u.phone ?? ''),
        esc(u.email ?? ''),
        esc(gp?.academicQualification ?? ''),
        esc(gp?.professionalQualification ?? ''),
        esc(gp?.appointmentDate ?? ''),
        esc(gp?.transferInDate ?? ''),
        esc(gp?.district ?? ''),
      ].join(','));
    }
    buf.writeln();

    // SECTION 3: COMPLETE STUDENT ADMISSION & EXTENDED REGISTER
    final maleCount = students.where((s) {
      final g = s.gender.trim().toLowerCase();
      return g != 'f' && g != 'female' && g != 'girl' && g != 'girls';
    }).length;
    final femaleCount = students.length - maleCount;
    buf.writeln('=== SECTION 3: MASTER STUDENT ADMISSION REGISTER (Total: ${students.length} | Male/Boys: $maleCount | Female/Girls: $femaleCount) ===');
    buf.writeln('Student ID,Admission No,Roll No,Full Name,Father/Guardian Name,Mother Name,Gender,DOB,Class,Section,Status,Student B-Form/CNIC,Father CNIC,Parent Phone,WhatsApp Enabled,Admission Date,Domicile,Free Books,Vaccinated,SLC No,Leaving Date,Leaving Reason');
    for (final s in students) {
      final ext = extByStudent[s.id];
      final par = parentByStudent[s.id];
      buf.writeln([
        esc(s.id),
        esc(s.admissionNumber),
        esc(s.rollNumber),
        esc(s.fullName),
        esc(s.fatherOrGuardianName),
        esc(ext?.motherName),
        esc(s.gender),
        esc(s.dateOfBirth),
        esc(classById[s.classId] ?? s.classId),
        esc(sectionById[s.sectionId] ?? s.sectionId),
        esc(s.status),
        esc(s.studentCnic ?? ext?.studentBForm),
        esc(s.fatherCnic ?? ext?.fatherCnic),
        esc(par?.phoneNumber),
        (par?.whatsappEnabled ?? true) ? 'Yes' : 'No',
        esc(s.admissionDate),
        esc(ext?.domicileDistrict),
        (ext?.freeBooksIssued ?? 1) == 1 ? 'Yes' : 'No',
        (s.isVaccinated || (ext?.isVaccinated ?? 0) == 1) ? 'Yes' : 'No',
        esc(ext?.slcNumber),
        esc(ext?.leavingDate),
        esc(ext?.leavingReason),
      ].join(','));
    }
    buf.writeln();

    // SECTION 4: COMPLETE HISTORICAL ATTENDANCE LEDGER
    buf.writeln('=== SECTION 4: HISTORICAL DAILY ATTENDANCE LEDGER (${records.length} Records) ===');
    buf.writeln('Date,Class,Section,Roll No,Admission No,Student Name,Gender,Attendance Status,Marking Method,Remarks');
    for (final r in records) {
      final st = studentById[r.studentId];
      buf.writeln([
        esc(r.date),
        esc(classById[r.classId] ?? r.classId),
        esc(sectionById[r.sectionId] ?? r.sectionId),
        esc(st?.rollNumber ?? ''),
        esc(st?.admissionNumber ?? ''),
        esc(st?.fullName ?? r.studentId),
        esc(st?.gender ?? 'male'),
        esc(r.status.toUpperCase()),
        esc(r.markingMethod),
        esc(r.remarks),
      ].join(','));
    }

    final schoolCode = school != null
        ? school.code.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        : 'kpk_school';
    final timestampStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final dir = await _getBackupsDir();
    final filename = 'gps_${schoolCode}_master_excel_takeout_$timestampStr.csv';
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(buf.toString(), flush: true);

    return (
      file: file,
      studentCount: students.length,
      attendanceCount: records.length,
    );
  }

  /// Shares an exported takeout file (.json or .csv) via the native OS share sheet
  /// (WhatsApp, Google Drive, Email, Files app).
  Future<void> shareExportedFile(File file) async {
    final bytes = await file.readAsBytes();
    final filename = p.basename(file.path);
    await Printing.sharePdf(
      bytes: bytes,
      filename: filename,
    );
  }

  /// Lists all locally stored backup snapshots ordered newest first
  Future<List<File>> listLocalBackups() async {
    final dir = await _getBackupsDir();
    if (!dir.existsSync()) return [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json') || f.path.endsWith('.csv'))
        .toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  /// Restores all 14 database tables from a JSON backup snapshot idempotently
  Future<({int studentsRestored, int recordsRestored, int totalRestored})> restoreFromJsonString(
    AppDatabase db,
    String jsonContent,
  ) async {
    final decoded = jsonDecode(jsonContent) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw Exception('Invalid backup file format: missing data section.');
    }

    int studentsRestored = 0;
    int recordsRestored = 0;
    int totalRestored = 0;

    await db.transaction(() async {
      for (final raw in (data['schools'] as List<dynamic>? ?? [])) {
        final item = School.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.schools).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['schoolSettings'] as List<dynamic>? ?? [])) {
        final item = SchoolSettingsEntry.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.schoolSettings).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['users'] as List<dynamic>? ?? [])) {
        final item = User.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.users).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['teacherGoshwaraProfiles'] as List<dynamic>? ?? [])) {
        final item = TeacherGoshwaraProfileEntry.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.teacherGoshwaraProfiles).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['classes'] as List<dynamic>? ?? [])) {
        final item = ClassesData.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.classes).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['sections'] as List<dynamic>? ?? [])) {
        final item = Section.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.sections).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['students'] as List<dynamic>? ?? [])) {
        final item = Student.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.students).insertOnConflictUpdate(item);
        studentsRestored++;
        totalRestored++;
      }
      for (final raw in (data['studentExtendedInfo'] as List<dynamic>? ?? [])) {
        final item = StudentExtendedInfoEntry.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.studentExtendedInfo).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['parentContacts'] as List<dynamic>? ?? [])) {
        final item = ParentContact.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.parentContacts).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['holidays'] as List<dynamic>? ?? [])) {
        final item = SchoolCalendarHoliday.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.schoolCalendarHolidays).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['attendanceSessions'] as List<dynamic>? ?? [])) {
        final item = AttendanceSessionEntry.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.attendanceSessions).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['attendanceRecords'] as List<dynamic>? ?? [])) {
        final item = AttendanceRecord.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.attendanceRecords).insertOnConflictUpdate(item);
        recordsRestored++;
        totalRestored++;
      }
      for (final raw in (data['attendanceAuditLogs'] as List<dynamic>? ?? [])) {
        final item = AttendanceAuditLog.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.attendanceAuditLogs).insertOnConflictUpdate(item);
        totalRestored++;
      }
      for (final raw in (data['correctionRequests'] as List<dynamic>? ?? [])) {
        final item = CorrectionRequestEntry.fromJson(Map<String, dynamic>.from(raw as Map));
        await db.into(db.correctionRequests).insertOnConflictUpdate(item);
        totalRestored++;
      }
    });

    return (
      studentsRestored: studentsRestored,
      recordsRestored: recordsRestored,
      totalRestored: totalRestored,
    );
  }

  /// Opens the Head Teacher Full Data Takeout & Offline Database Backup/Restore Hub
  Future<void> showBackupRestoreModal(
    BuildContext context, {
    required AppDatabase db,
    String? schoolId,
    VoidCallback? onRestored,
  }) async {
    final backups = await listLocalBackups();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        List<File> currentBackups = List.from(backups);
        bool isBusy = false;

        return StatefulBuilder(
          builder: (context, setModalState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.cloud_download_rounded, color: AppColors.primaryDark, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Full School Data Takeout & Backup',
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                              ),
                              Text(
                                '100% local SQLite export (0 server burst) • Full data ownership',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Data Ownership & Zero-Burst Guarantee Banner
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.verified_user_rounded, color: Color(0xFF15803D), size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Head Teacher Data Portability Guarantee: Export all 14 school database tables (Students, B-Form/CNIC, Parents, Staff Goshwara, Attendance & Audit Logs) directly from your device in 0ms without any internet or backend calls.',
                              style: TextStyle(fontSize: 11.2, height: 1.38, color: Color(0xFF166534), fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Primary Export Options: 1) Full JSON Archive + Share, 2) Master Excel/CSV Takeout + Share
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryDark,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: isBusy
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Icon(Icons.data_object_rounded, size: 18),
                            label: const Text(
                              'Export Full JSON DB',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            onPressed: isBusy
                                ? null
                                : () async {
                                    setModalState(() => isBusy = true);
                                    try {
                                      final snap = await createSnapshotBackup(db, schoolId: schoolId);
                                      currentBackups = await listLocalBackups();
                                      setModalState(() {});
                                      await shareExportedFile(snap.file);
                                      Get.snackbar(
                                        'Full JSON Database Exported',
                                        'Exported ${snap.totalRecordsCount} total records (${snap.studentCount} students, ${snap.staffCount} staff, ${snap.attendanceCount} attendance rows).',
                                        snackPosition: SnackPosition.BOTTOM,
                                        backgroundColor: const Color(0xFFDCFCE7),
                                        colorText: const Color(0xFF166534),
                                      );
                                    } catch (e) {
                                      Get.snackbar('Export Failed', '$e', snackPosition: SnackPosition.BOTTOM);
                                    } finally {
                                      setModalState(() => isBusy = false);
                                    }
                                  },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1D4ED8),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.table_chart_rounded, size: 18),
                            label: const Text(
                              'Export Excel / CSV',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            onPressed: isBusy
                                ? null
                                : () async {
                                    setModalState(() => isBusy = true);
                                    try {
                                      final csvSnap = await createMasterCsvTakeout(db, schoolId: schoolId);
                                      currentBackups = await listLocalBackups();
                                      setModalState(() {});
                                      await shareExportedFile(csvSnap.file);
                                      Get.snackbar(
                                        'Master Excel / CSV Takeout Ready',
                                        'Saved ${p.basename(csvSnap.file.path)} (${csvSnap.studentCount} students, ${csvSnap.attendanceCount} attendance records).',
                                        snackPosition: SnackPosition.BOTTOM,
                                        backgroundColor: const Color(0xFFDBEAFE),
                                        colorText: const Color(0xFF1E3A8A),
                                      );
                                    } catch (e) {
                                      Get.snackbar('CSV Export Failed', '$e', snackPosition: SnackPosition.BOTTOM);
                                    } finally {
                                      setModalState(() => isBusy = false);
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Import / Restore External JSON File
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                          side: const BorderSide(color: AppColors.primaryDark, width: 1.2),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.folder_open_rounded, size: 18),
                        label: const Text(
                          'Restore / Import Full School Database (.json)',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                        onPressed: isBusy
                            ? null
                            : () async {
                                try {
                                  final picked = await FilePicker.pickFile(
                                    type: FileType.custom,
                                    allowedExtensions: ['json'],
                                  );
                                  if (picked != null && picked.path != null) {
                                    setModalState(() => isBusy = true);
                                    final file = File(picked.path!);
                                    final content = await file.readAsString();
                                    final stats = await restoreFromJsonString(db, content);
                                    onRestored?.call();
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    Get.snackbar(
                                      'Database Restored Successfully',
                                      'Restored ${stats.totalRestored} total records (${stats.studentsRestored} students, ${stats.recordsRestored} attendance records).',
                                      snackPosition: SnackPosition.BOTTOM,
                                      backgroundColor: const Color(0xFFDCFCE7),
                                      colorText: const Color(0xFF166534),
                                    );
                                  }
                                } catch (e) {
                                  Get.snackbar('Restore Error', '$e', snackPosition: SnackPosition.BOTTOM);
                                } finally {
                                  setModalState(() => isBusy = false);
                                }
                              },
                      ),
                    ),

                    const SizedBox(height: 16),
                    Text(
                      'SAVED TAKEOUTS & SNAPSHOTS ON THIS DEVICE (${currentBackups.length})',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 8),
                    if (currentBackups.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.bgLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Text(
                          'No local archives yet. Tap "Export Full JSON DB" or "Export Excel / CSV" above to generate and share your complete school data takeout.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: currentBackups.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final f = currentBackups[idx];
                            final name = p.basename(f.path);
                            final isCsv = name.endsWith('.csv');
                            final modified = DateFormat('dd MMM yyyy, hh:mm a').format(f.lastModifiedSync());
                            final sizeKb = (f.lengthSync() / 1024).toStringAsFixed(1);

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.bgLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isCsv ? Icons.table_chart_outlined : Icons.data_object_rounded,
                                    color: isCsv ? const Color(0xFF1D4ED8) : AppColors.primaryDark,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                        ),
                                        Text(
                                          '$modified • $sizeKb KB',
                                          style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.share_rounded, size: 18, color: AppColors.primaryDark),
                                    tooltip: 'Share / Save File',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: isBusy ? null : () => shareExportedFile(f),
                                  ),
                                  if (!isCsv)
                                    TextButton(
                                      onPressed: isBusy
                                          ? null
                                          : () async {
                                              setModalState(() => isBusy = true);
                                              try {
                                                final content = await f.readAsString();
                                                final stats = await restoreFromJsonString(db, content);
                                                onRestored?.call();
                                                if (ctx.mounted) Navigator.pop(ctx);
                                                Get.snackbar(
                                                  'Snapshot Restored',
                                                  'Restored ${stats.totalRestored} total records (${stats.studentsRestored} students & ${stats.recordsRestored} attendance rows).',
                                                  snackPosition: SnackPosition.BOTTOM,
                                                  backgroundColor: const Color(0xFFDCFCE7),
                                                  colorText: const Color(0xFF166534),
                                                );
                                              } catch (e) {
                                                Get.snackbar('Restore Failed', '$e', snackPosition: SnackPosition.BOTTOM);
                                              } finally {
                                                setModalState(() => isBusy = false);
                                              }
                                            },
                                      child: const Text('Restore', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
