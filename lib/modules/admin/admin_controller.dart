import 'dart:convert';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart' show Color;
import 'package:get/get.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/kpk_register_helper.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../attendance/attendance_controller.dart';
import '../auth/auth_controller.dart';
import '../pdf_reports/pdf_reports_controller.dart';
import '../../core/services/notification_service.dart';

class AdminController extends GetxController {
  final StudentRepository studentRepository;
  final AttendanceRepository attendanceRepository;

  AdminController({
    required this.studentRepository,
    required this.attendanceRepository,
  });

  final Rx<School?> school = Rx<School?>(null);
  final Rx<SchoolSettingsModel?> settings = Rx<SchoolSettingsModel?>(null);
  final RxList<SchoolCalendarHoliday> holidays = <SchoolCalendarHoliday>[].obs;
  final RxList<User> teachers = <User>[].obs;
  final RxList<CorrectionRequestModel> correctionRequests = <CorrectionRequestModel>[].obs;
  final RxList<AttendanceAuditLog> auditLogs = <AttendanceAuditLog>[].obs;
  final RxBool isLoading = false.obs;

  String get currentSchoolId =>
      Get.find<AuthController>().currentUser.value?.schoolId ?? '';

  void resetState() {
    school.value = null;
    settings.value = null;
    holidays.clear();
    teachers.clear();
    correctionRequests.clear();
    auditLogs.clear();
  }

  @override
  void onInit() {
    super.onInit();
    loadAllAdminData();
  }

  Future<void> loadAllAdminData() async {
    final sid = currentSchoolId;
    if (sid.isEmpty) {
      resetState();
      return;
    }
    isLoading.value = true;
    try {
      await studentRepository.ensureOfficialKpkHolidays(sid);
      school.value = await studentRepository.getSchool(sid);
      settings.value = await studentRepository.getSchoolSettings(sid);
      holidays.assignAll(await studentRepository.getAllHolidaysForSchool(sid));
      teachers.assignAll(await studentRepository.getTeachers(sid));
      correctionRequests.assignAll(await attendanceRepository.getCorrectionRequests(schoolId: sid));
      auditLogs.assignAll(await attendanceRepository.getRecentAuditLogs(limit: 100));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _refreshDependentControllers() async {
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().loadStudentsAndAttendance();
    }
    if (Get.isRegistered<PdfReportsController>()) {
      await Get.find<PdfReportsController>().refreshReportPeriodSummary();
    }
  }

  Future<void> saveSchoolSetup({
    required String name,
    required String code,
    required String address,
    required String phone,
    required String schoolType,
    required String district,
    required String tehsil,
    required String circleOffice,
    required String climateZone,
    required String openingTime,
    required String closingTime,
    required String lateCutoffTime,
    required String headTeacherName,
  }) async {
    final sid = currentSchoolId;
    final curSchool = school.value;
    final newSettings = SchoolSettingsModel(
      schoolId: sid,
      schoolType: schoolType,
      district: district,
      tehsil: tehsil,
      circleOffice: circleOffice,
      climateZone: climateZone,
      openingTime: openingTime,
      closingTime: closingTime,
      lateCutoffTime: lateCutoffTime,
      headTeacherName: headTeacherName,
    );

    await studentRepository.updateSchoolAndSettings(
      schoolId: sid,
      name: name,
      code: code,
      address: address,
      phone: phone,
      academicYearStart: curSchool?.academicYearStart ?? '2026-04-01',
      academicYearEnd: curSchool?.academicYearEnd ?? '2027-03-31',
      settings: newSettings,
    );

    await loadAllAdminData();
    await _refreshDependentControllers();
    Get.snackbar('KPK School Profile Saved', 'Updated school configuration and attendance cutoff rules.');
  }

  Future<void> addHoliday(String date, String description) async {
    await studentRepository.addHoliday(
      schoolId: currentSchoolId,
      date: date,
      description: description,
    );
    await loadAllAdminData();
    await _refreshDependentControllers();
    Get.snackbar('Holiday Added', 'Added "$description" ($date) to non-instructional calendar.');
  }

  Future<void> addHolidayRange({
    required DateTime start,
    required DateTime end,
    required String description,
  }) async {
    final entries = KpkGazettedHolidays.expandDateRange(
      start: start,
      end: end,
      description: description,
    );
    final count = await studentRepository.addHolidaysBatch(
      schoolId: currentSchoolId,
      entries: entries,
    );
    await loadAllAdminData();
    await _refreshDependentControllers();
    Get.snackbar(
      'Vacation / Closure Range Added',
      'Added $count non-Sunday closure dates for "$description" to calendar.',
    );
  }

  Future<void> syncOfficialKpkGazettedHolidays() async {
    final count = await studentRepository.addHolidaysBatch(
      schoolId: currentSchoolId,
      entries: KpkGazettedHolidays.official2026Holidays,
    );
    await loadAllAdminData();
    await _refreshDependentControllers();
    Get.snackbar(
      'School Holidays Synced',
      'Loaded $count school holidays for 2026.',
    );
  }

  Future<void> removeHoliday(String id) async {
    await studentRepository.deleteHoliday(id);
    await loadAllAdminData();
    await _refreshDependentControllers();
  }

  Future<void> addClassSection({
    required String className,
    required int numericLevel,
    required String sectionName,
    String? teacherId,
  }) async {
    await studentRepository.createClassWithSection(
      schoolId: currentSchoolId,
      className: className,
      numericLevel: numericLevel,
      sectionName: sectionName,
      teacherId: teacherId,
    );
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().loadClasses();
    }
    Get.snackbar('Class Created', 'Added $className ($sectionName) to school structure.');
  }

  Future<bool> renameClass({
    required String classId,
    required String newName,
  }) async {
    final isAdmin = Get.find<AuthController>().currentUser.value?.isAdmin ?? false;
    if (!isAdmin) {
      Get.snackbar('Access Denied', 'Only Head Teacher / Admin can rename classes.');
      return false;
    }
    try {
      await studentRepository.renameClass(
        classId: classId,
        schoolId: currentSchoolId,
        newName: newName,
      );
      await loadAllAdminData();
      if (Get.isRegistered<AttendanceController>()) {
        await Get.find<AttendanceController>().loadClasses();
      }
      Get.snackbar('Class Renamed', 'Updated class name to "${newName.trim()}".');
      return true;
    } catch (e) {
      Get.snackbar('Rename Failed', e.toString().replaceAll('Exception: ', ''));
      return false;
    }
  }

  /// Ensures the 7 default primary classes (NURSERY, KG, Grade 1..Grade 5) exist for this school.
  Future<int> seedDefaultClasses() async {
    const defaults = [
      (name: 'NURSERY', level: 0),
      (name: 'KG', level: 1),
      (name: 'Grade 1', level: 2),
      (name: 'Grade 2', level: 3),
      (name: 'Grade 3', level: 4),
      (name: 'Grade 4', level: 5),
      (name: 'Grade 5', level: 6),
    ];
    final existing = await studentRepository.getClasses(currentSchoolId);
    final existingNames = existing.map((c) => c.name.trim().toLowerCase()).toSet();
    int added = 0;
    for (final d in defaults) {
      if (!existingNames.contains(d.name.toLowerCase())) {
        await studentRepository.createClassWithSection(
          schoolId: currentSchoolId,
          className: d.name,
          numericLevel: d.level,
          sectionName: 'Section A',
        );
        added++;
      }
    }
    if (added > 0) {
      await loadAllAdminData();
      if (Get.isRegistered<AttendanceController>()) {
        await Get.find<AttendanceController>().loadClasses();
      }
      Get.snackbar('Default Classes Added', 'Added $added default class${added == 1 ? '' : 'es'}.');
    }
    return added;
  }

  Future<void> assignClassFormMaster({
    required String classId,
    required String className,
    required String? teacherId,
    required String teacherName,
  }) async {
    await studentRepository.assignFormMaster(
      classId: classId,
      teacherId: teacherId,
    );
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().refreshSchoolWideKpis();
      final attCtrl = Get.find<AttendanceController>();
      if (attCtrl.selectedClass.value?.id == classId) {
        await attCtrl.loadSections(classId);
      }
    }
    Get.snackbar(
      'Form Master Assigned',
      '$teacherName is now Form Master for $className.',
    );
  }

  Future<void> addTeacher({
    required String name,
    required String email,
    required String phone,
    required String role,
    required String pinCode,
    String? password,
    String? avatarUrl,
    String? cnic,
    String? designation,
    String? assignedClassId,
  }) async {
    await studentRepository.createTeacher(
      schoolId: currentSchoolId,
      name: name,
      email: email,
      phone: phone,
      role: role,
      pinCode: pinCode,
      password: password,
      avatarUrl: avatarUrl,
      cnic: cnic,
      designation: designation,
      assignedClassId: assignedClassId,
    );
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().refreshSchoolWideKpis();
    }
    Get.snackbar('Staff Registered', 'Created credentials for $name with individual login.');
  }

  /// Bulk import classes & sections from CSV (Format: Class Name, Numeric Level, Section Name)
  Future<int> importClassesFromCsv(String csvContent) async {
    final sid = currentSchoolId;
    if (sid.isEmpty) return 0;

    final lines = csvContent
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    int imported = 0;
    for (int i = 0; i < lines.length; i++) {
      final cols = lines[i].split(',').map((c) => c.trim()).toList();
      if (cols.isEmpty || cols[0].isEmpty) continue;

      final firstLower = cols[0].toLowerCase();
      if (i == 0 && (firstLower.contains('class') && firstLower.contains('name') || firstLower == 'classname')) {
        continue;
      }

      final className = cols[0];
      final level = cols.length > 1 ? (int.tryParse(cols[1]) ?? 0) : 0;
      final sectionName = (cols.length > 2 && cols[2].isNotEmpty) ? cols[2] : 'Section A';

      await studentRepository.createClassWithSection(
        schoolId: sid,
        className: className,
        numericLevel: level,
        sectionName: sectionName,
        triggerLiveSync: false,
      );
      imported++;
    }

    if (imported > 0) {
      studentRepository.syncRepository?.triggerMutation();
    }
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().loadClasses();
    }
    Get.snackbar(
      'Classes CSV Import Complete',
      'Successfully imported $imported class/section entries.',
    );
    return imported;
  }

  /// Bulk import staff/teachers from CSV (Format: Full Name, Email, Phone, Role, Designation, CNIC, PIN)
  Future<int> importStaffFromCsv(String csvContent) async {
    final isAdmin = Get.find<AuthController>().currentUser.value?.isAdmin ?? false;
    if (!isAdmin) {
      Get.snackbar('Access Denied', 'Only School Administrators can import staff.');
      return 0;
    }

    final sid = currentSchoolId;
    if (sid.isEmpty) return 0;

    final existingTeachers = await studentRepository.getTeachers(sid);
    final existingEmails = existingTeachers
        .map((t) => (t.email ?? '').trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();
    final existingPhones = existingTeachers
        .map((t) => (t.phone ?? '').replaceAll(RegExp(r'\D'), ''))
        .where((p) => p.isNotEmpty)
        .toSet();

    final lines = csvContent
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    int imported = 0;
    int skipped = 0;
    for (int i = 0; i < lines.length; i++) {
      final cols = lines[i].split(',').map((c) => c.trim()).toList();
      if (cols.isEmpty || cols[0].isEmpty) continue;

      final firstLower = cols[0].toLowerCase();
      if (i == 0 && (firstLower.contains('name') || firstLower == 'staff')) {
        continue;
      }

      final name = cols[0];
      final email = cols.length > 1 ? cols[1].trim() : '';
      final phone = cols.length > 2 ? cols[2].trim() : '';
      final normEmail = email.toLowerCase();
      final normPhone = phone.replaceAll(RegExp(r'\D'), '');

      if ((normEmail.isNotEmpty && existingEmails.contains(normEmail)) ||
          (normPhone.isNotEmpty && existingPhones.contains(normPhone))) {
        skipped++;
        continue;
      }

      final rawRole = cols.length > 3 ? cols[3].toLowerCase() : 'teacher';
      final role = (rawRole == 'admin' || rawRole == 'head_teacher') ? 'admin' : 'teacher';
      final rawDesig = (cols.length > 4 && cols[4].isNotEmpty) ? cols[4].toUpperCase() : 'PST';
      final designation = rawDesig.contains('PSHT') || rawDesig.contains('HEAD')
          ? 'PSHT'
          : rawDesig.contains('SPST') || rawDesig.contains('SENIOR')
              ? 'SPST'
              : 'PST';
      final cnic = (cols.length > 5 && cols[5].isNotEmpty) ? cols[5] : null;
      final pinCode = (cols.length > 6 && cols[6].length == 4) ? cols[6] : '1234';

      final createdUser = await studentRepository.createTeacher(
        schoolId: sid,
        name: name,
        email: email,
        phone: phone,
        role: role,
        pinCode: pinCode,
        cnic: cnic,
        designation: designation,
        triggerLiveSync: false,
      );

      // Optional extended Goshwara service particulars (cols 7..19)
      if (cols.length > 7) {
        String col(int idx) => idx < cols.length ? cols[idx].trim() : '';
        final existingProfile = await studentRepository.getTeacherGoshwaraProfile(createdUser.id);
        await studentRepository.saveTeacherGoshwaraProfile(
          existingProfile.copyWith(
            fatherName: col(7).isNotEmpty ? col(7) : null,
            personalNo: col(8).isNotEmpty ? col(8) : null,
            dob: col(9).isNotEmpty ? col(9) : null,
            academicQualification: col(10).isNotEmpty ? col(10) : null,
            professionalQualification: col(11).isNotEmpty ? col(11) : null,
            appointmentDate: col(12).isNotEmpty ? col(12) : null,
            transferInDate: col(13).isNotEmpty ? col(13) : null,
            currentBps: col(14).isNotEmpty ? col(14) : null,
            bpsAwardDate: col(15).isNotEmpty ? col(15) : null,
            basicPay: double.tryParse(col(16).replaceAll(',', '')),
            village: col(17).isNotEmpty ? col(17) : null,
            unionCouncil: col(18).isNotEmpty ? col(18) : null,
            district: col(19).isNotEmpty ? col(19) : null,
          ),
        );
      }

      if (normEmail.isNotEmpty) existingEmails.add(normEmail);
      if (normPhone.isNotEmpty) existingPhones.add(normPhone);
      imported++;
    }

    if (imported > 0) {
      studentRepository.syncRepository?.triggerMutation();
    }
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().refreshSchoolWideKpis();
    }
    Get.snackbar(
      'Staff CSV Import Complete',
      skipped > 0
          ? 'Imported $imported staff account(s). Skipped $skipped duplicate(s).'
          : 'Successfully imported $imported staff account(s).',
    );
    return imported;
  }

  Future<bool> deleteTeacher({
    required User teacher,
    required String confirmationText,
  }) async {
    final authCtrl = Get.find<AuthController>();
    final currentUser = authCtrl.currentUser.value;
    if (currentUser == null || currentUser.role.toLowerCase() != 'admin') {
      Get.snackbar(
        'Access Denied',
        'Only the Head Teacher / Admin can delete staff members.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
    if (teacher.id == currentUser.id) {
      Get.snackbar(
        'Not Allowed',
        'You cannot delete your own account.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
    if (confirmationText.trim().toUpperCase() != 'DELETE') {
      Get.snackbar(
        'Confirmation Required',
        'Please type DELETE to confirm removing ${teacher.name}.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    try {
      await studentRepository.deleteTeacher(
        teacherId: teacher.id,
        schoolId: currentSchoolId,
      );
      await loadAllAdminData();
      if (Get.isRegistered<AttendanceController>()) {
        await Get.find<AttendanceController>().refreshSchoolWideKpis();
      }
      Get.snackbar(
        'Staff Removed',
        '${teacher.name} has been removed from active staff. Historical attendance records were preserved.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } catch (e) {
      Get.snackbar(
        'Delete Failed',
        'Could not remove ${teacher.name}: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }

  Future<void> updateTeacherProfile({
    required String teacherId,
    String? name,
    String? email,
    String? phone,
    String? role,
    String? password,
    String? pinCode,
    String? avatarUrl,
    String? cnic,
    String? designation,
    bool? isActive,
    bool? isTeaching,
    String? assignedClassId,
  }) async {
    await studentRepository.updateTeacher(
      teacherId: teacherId,
      schoolId: currentSchoolId,
      name: name,
      email: email,
      phone: phone,
      role: role,
      password: password,
      pinCode: pinCode,
      avatarUrl: avatarUrl,
      cnic: cnic,
      designation: designation,
      isActive: isActive,
      isTeaching: isTeaching,
      assignedClassId: assignedClassId,
    );
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      final att = Get.find<AttendanceController>();
      await att.loadClasses();
      await att.refreshSchoolWideKpis();
    }
    Get.snackbar('Staff Profile Updated', 'Saved changes to staff record and assignments.');
  }

  Future<void> updateTeacherAvatar({
    required String teacherId,
    required String avatarUrl,
  }) async {
    await studentRepository.updateTeacherAvatar(
      teacherId: teacherId,
      schoolId: currentSchoolId,
      avatarUrl: avatarUrl,
    );
    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().refreshSchoolWideKpis();
    }
  }

  // Admin / Head Teacher In-App Password & PIN Reset for any Teacher (Works 100% Offline)
  Future<void> resetTeacherCredentials({
    required String teacherId,
    required String teacherName,
    required String newPassword,
    String? newPin,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await (studentRepository.db.update(studentRepository.db.users)
          ..where((t) => t.id.equals(teacherId)))
        .write(
      UsersCompanion(
        pinCodeHash: (newPin != null && newPin.isNotEmpty) ? drift.Value(newPin) : const drift.Value.absent(),
        updatedAt: drift.Value(now),
      ),
    );

    await studentRepository.syncDao.enqueue(
      targetTable: 'users',
      recordId: teacherId,
      operation: 'UPDATE',
      payloadJson: jsonEncode({
        'id': teacherId,
        'school_id': currentSchoolId,
        'password_hash': newPassword,
        if (newPin != null && newPin.isNotEmpty) 'pin_code_hash': newPin,
        'updated_at': now,
      }),
      idempotencyKey: 'pwd_reset_${teacherId}_$now',
    );

    await loadAllAdminData();
    Get.snackbar(
      'Credentials Reset Successfully',
      'New credentials configured for $teacherName. Teacher can sign in immediately.',
      backgroundColor: const Color(0xFFDCFCE7),
      colorText: const Color(0xFF166534),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> decideCorrectionRequest(CorrectionRequestModel req, String decision) async {
    final userId = Get.find<AuthController>().currentUser.value?.id ?? 'usr_admin_001';
    await attendanceRepository.reviewCorrectionRequest(
      request: req,
      decision: decision,
      reviewedByUserId: userId,
      reviewRemarks: 'Reviewed by Head Teacher',
    );

    // Push cloud notification to requesting teacher
    final isReopenReq = req.proposedStatus == 'reopen_register' ||
        req.studentId == '__reopen_register__';
    try {
      final isApproved = decision.toLowerCase() == 'approved';
      NotificationService.instance.sendSchoolAlert(
        targetUserId: req.requestedByUserId,
        type: isApproved ? 'correction_approved' : 'correction_request',
        title: isReopenReq
            ? (isApproved ? '✅ Register Reopen Approved' : '❌ Register Reopen Rejected')
            : (isApproved ? '✅ Attendance Correction Approved' : '❌ Correction Request Rejected'),
        bodyText: isReopenReq
            ? 'Your request to reopen ${req.studentName} (${req.date}) was $decision by Head Teacher.'
            : 'Correction request for ${req.studentName} (${req.date}) was marked as $decision by Head Teacher.',
        data: {
          'requestId': req.id,
          'studentId': req.studentId,
          'decision': decision,
        },
      );
    } catch (_) {}

    await loadAllAdminData();
    if (Get.isRegistered<AttendanceController>()) {
      await Get.find<AttendanceController>().loadStudentsAndAttendance();
    }
    Get.snackbar(
      isReopenReq
          ? 'Reopen ${decision.toUpperCase()}'
          : 'Correction ${decision.toUpperCase()}',
      isReopenReq
          ? 'Register reopen request for ${req.studentName} (${req.date}) marked as $decision.'
          : 'Correction request for ${req.studentName} (${req.date}) marked as $decision.',
    );
  }
}
