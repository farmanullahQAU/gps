import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/one_ui_toast.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../data/repositories/student_repository.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import '../../pdf_reports/pdf_reports_controller.dart';
import '../../pdf_reports/views/school_leaving_certificate_view.dart';
import '../students_controller.dart';

/// Dedicated, PIN-free Student Status, KPK Struck-Off & Re-Admission Governance Screen.
/// - Active students: structured KPK E&SED struck-off reason selection + effective date.
/// - Struck-off students: Admin-only KPK Re-Admission (`دوبارہ داخلہ`) issuing a NEW
///   Dakhil Kharij / Admission Number while keeping the previous struck-off record intact.
/// - SLC-issued students: permanent status summary + quick link to SLC view.
class StudentStatusGovernanceView extends StatefulWidget {
  final Student student;

  const StudentStatusGovernanceView({super.key, required this.student});

  @override
  State<StudentStatusGovernanceView> createState() => _StudentStatusGovernanceViewState();
}

class _StudentStatusGovernanceViewState extends State<StudentStatusGovernanceView> {
  final StudentsController _studentsCtrl = Get.find<StudentsController>();
  final AttendanceController _attCtrl = Get.find<AttendanceController>();

  static const List<Map<String, String>> _kpkStruckOffReasons = [
    {
      'title': 'Continuous Absence (6+ Working Days)',
      'urdu': 'مسلسل غیر حاضری (6 یوم یا زائد)',
    },
    {
      'title': 'Long Absence Without Application',
      'urdu': 'بغیر درخواست طویل غیر حاضری',
    },
    {
      'title': 'Family Migrated / Relocated',
      'urdu': 'خاندان کی نقل مکانی',
    },
    {
      'title': 'Admitted to Another School / Madrassah',
      'urdu': 'دوسرے سکول / مدرسہ میں داخلہ',
    },
    {
      'title': 'Overage / Discontinued Studies',
      'urdu': 'زائد العمر / تعلیم ترک کرنا',
    },
    {
      'title': 'Other Official Reason',
      'urdu': 'دیگر سرکاری وجہ',
    },
  ];

  late Student _student;
  StudentExtendedInfoModel? _extInfo;
  bool _isLoading = true;
  bool _isSubmitting = false;

  // Strike-off form state
  String _selectedReason = _kpkStruckOffReasons.first['title']!;
  final TextEditingController _customReasonCtrl = TextEditingController(
    text: _kpkStruckOffReasons.first['title']!,
  );
  DateTime _effectiveDate = DateTime.now();
  bool _confirmed = false;

  // Re-admission (new Dakhil Kharij number) state
  static const List<String> _kpkReadmitPresets = [
    'Parent written application approved',
    'Returned after family migration',
    'Medical recovery — resumed school',
  ];
  final TextEditingController _newAdmNoCtrl = TextEditingController();
  final TextEditingController _readmitRemarksCtrl = TextEditingController();
  DateTime _readmitDate = DateTime.now();
  ClassesData? _targetClass;
  Section? _targetSection;

  bool get _isAdmin =>
      Get.isRegistered<AuthController>() &&
      (Get.find<AuthController>().currentUser.value?.isAdmin ?? false);

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    _loadInitialData();
  }

  @override
  void dispose() {
    _customReasonCtrl.dispose();
    _newAdmNoCtrl.dispose();
    _readmitRemarksCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    try {
      final repo = _studentsCtrl.studentRepository;
      final ext = await repo.getExtendedInfo(_student.id);
      if (_student.status == 'inactive') {
        final suggested = await repo.suggestNextAdmissionNumber(_student.schoolId);
        _newAdmNoCtrl.text = suggested;
        if (_attCtrl.classesList.isEmpty) {
          await _attCtrl.loadClasses();
        }
        _targetClass = _attCtrl.classesList.firstWhereOrNull((c) => c.id == _student.classId) ??
            _attCtrl.selectedClass.value ??
            _attCtrl.classesList.firstOrNull;
        if (_targetClass != null) {
          final secs = await repo.getSections(_targetClass!.id, schoolId: _student.schoolId);
          _targetSection = secs.firstWhereOrNull((s) => s.id == _student.sectionId) ?? secs.firstOrNull;
        }
      }
      if (!mounted) return;
      setState(() {
        _extInfo = ext;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDate({required bool isReadmit}) async {
    final now = SubscriptionService.instance.effectiveNow;
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);

    DateTime minDate;
    if (isReadmit) {
      final struckDt = DateTime.tryParse((_extInfo?.leavingDate ?? '').trim());
      minDate = struckDt != null
          ? DateTime(struckDt.year, struckDt.month + 1, 1)
          : monthStart;
    } else {
      final admDt = DateTime.tryParse(_student.admissionDate.trim());
      minDate = (admDt != null && admDt.isAfter(monthStart))
          ? DateTime(admDt.year, admDt.month, admDt.day)
          : monthStart;
    }

    if (minDate.isAfter(today)) minDate = today;

    DateTime initial = isReadmit ? _readmitDate : _effectiveDate;
    initial = DateTime(initial.year, initial.month, initial.day);
    if (initial.isBefore(minDate)) initial = minDate;
    if (initial.isAfter(today)) initial = today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() {
        if (isReadmit) {
          _readmitDate = picked;
        } else {
          _effectiveDate = picked;
        }
      });
    }
  }

  Future<void> _submitStrikeOff() async {
    if (!_isAdmin) return;
    if (SubscriptionService.instance.isClockTampered) {
      OneUiToast.show(
        'Phone date/time was manually altered. Enable Automatic Date & Time to continue.',
        title: 'Clock Integrity Alert',
        type: OneUiToastType.error,
      );
      return;
    }
    final finalReason = _customReasonCtrl.text.trim();

    if (finalReason.isEmpty) {
      OneUiToast.show(
        'Please select or type the exact official struck-off reason.',
        title: 'Reason Required',
        type: OneUiToastType.warning,
      );
      return;
    }

    if (!_confirmed) {
      OneUiToast.show(
        'Please toggle the confirmation switch before striking off.',
        title: 'Confirmation Needed',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      HapticFeedback.mediumImpact();
      final isoDate = DateFormat('yyyy-MM-dd').format(_effectiveDate);
      await _studentsCtrl.studentRepository.strikeOffStudent(
        student: _student,
        reason: finalReason,
        leavingDateIso: isoDate,
      );
      try {
        final adminName = Get.isRegistered<AuthController>()
            ? (Get.find<AuthController>().currentUser.value?.name ?? 'Head Teacher')
            : 'Head Teacher';
        NotificationService.instance.sendSchoolAlert(
          type: 'student_struck_off',
          title: '🚫 Student Struck Off',
          bodyText: '$adminName struck off ${_student.fullName} (Adm #${_student.admissionNumber}) effective $isoDate — $finalReason.',
          data: {
            'studentId': _student.id,
            'admissionNumber': _student.admissionNumber,
          },
        );
      } catch (_) {}
      await _studentsCtrl.loadStudents();
      await _attCtrl.loadStudentsAndAttendance();
      if (Get.isRegistered<PdfReportsController>()) {
        await Get.find<PdfReportsController>().refreshReportPeriodSummary();
      }
      if (!mounted) return;
      Get.back(result: true);
      OneUiToast.show(
        '${_student.fullName} recorded as Struck Off in register & Dakhil Kharij.',
        title: 'Student Struck Off',
        type: OneUiToastType.success,
      );
    } catch (e) {
      OneUiToast.show(
        e.toString().replaceAll('Exception: ', ''),
        title: 'Action Failed',
        type: OneUiToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitReadmission() async {
    if (!_isAdmin) return;
    if (SubscriptionService.instance.isClockTampered) {
      OneUiToast.show(
        'Phone date/time was manually altered. Enable Automatic Date & Time to continue.',
        title: 'Clock Integrity Alert',
        type: OneUiToastType.error,
      );
      return;
    }
    final newAdm = _newAdmNoCtrl.text.trim();
    if (newAdm.isEmpty) {
      OneUiToast.show(
        'Please enter a new Dakhil Kharij / Admission Number.',
        title: 'Admission No Required',
        type: OneUiToastType.warning,
      );
      return;
    }
    if (_targetClass == null || _targetSection == null) {
      OneUiToast.show(
        'Please select a class for re-admission.',
        title: 'Class Required',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      HapticFeedback.mediumImpact();
      final isoDate = DateFormat('yyyy-MM-dd').format(_readmitDate);
      final newStudent = await _studentsCtrl.studentRepository.readmitStruckOffStudentWithNewAdmissionNo(
        previousRecord: _student,
        newAdmissionNumber: newAdm,
        targetClassId: _targetClass!.id,
        targetSectionId: _targetSection!.id,
        readmissionDateIso: isoDate,
        readmissionRemarks: _readmitRemarksCtrl.text.trim(),
      );
      try {
        final adminName = Get.isRegistered<AuthController>()
            ? (Get.find<AuthController>().currentUser.value?.name ?? 'Head Teacher')
            : 'Head Teacher';
        NotificationService.instance.sendSchoolAlert(
          type: 'student_readmitted',
          title: '✅ Student Re-Admitted',
          bodyText: '$adminName re-admitted ${newStudent.fullName} with Adm #${newStudent.admissionNumber} (Prev #${_student.admissionNumber}) in ${_targetClass!.name}.',
          data: {
            'studentId': newStudent.id,
            'admissionNumber': newStudent.admissionNumber,
          },
        );
      } catch (_) {}
      await _studentsCtrl.loadStudents();
      await _attCtrl.loadStudentsAndAttendance();
      if (Get.isRegistered<PdfReportsController>()) {
        await Get.find<PdfReportsController>().refreshReportPeriodSummary();
      }
      if (!mounted) return;
      Get.back(result: true);
      OneUiToast.show(
        '${newStudent.fullName} re-admitted with NEW Adm #${newStudent.admissionNumber}.',
        title: 'Student Re-Admitted',
        type: OneUiToastType.success,
      );
    } catch (e) {
      OneUiToast.show(
        e.toString().replaceAll('Exception: ', ''),
        title: 'Re-Admission Failed',
        type: OneUiToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        backgroundColor: canvas,
        foregroundColor: headline,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Text(
          'Student Status & Register',
          style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.35, color: headline),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
              children: [
                _buildStudentHeaderCard(context, surface, border, headline, muted),
                const SizedBox(height: 16),
                if (_student.status == 'active')
                  _buildStrikeOffSection(context, surface, border, headline, muted)
                else if (_student.status == 'inactive')
                  _buildReadmissionSection(context, surface, border, headline, muted)
                else
                  _buildSlcIssuedSection(context, surface, border, headline, muted),
              ],
            ),
    );
  }

  Widget _buildStudentHeaderCard(
    BuildContext context,
    Color surface,
    Color border,
    Color headline,
    Color muted,
  ) {
    final isActive = _student.status == 'active';
    final isStruckOff = _student.status == 'inactive';
    final statusColor = isActive
        ? const Color(0xFF16A34A)
        : (isStruckOff ? const Color(0xFFDC2626) : const Color(0xFFD97706));
    final statusLabel = isActive
        ? 'ACTIVE ENROLLED'
        : (isStruckOff ? 'STRUCK OFF' : 'SLC ISSUED');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          StudentAvatar(
            name: _student.fullName,
            photoUrl: _student.photoUrl,
            gender: _student.gender,
            radius: 24,
            badgeText: _student.rollNumber ?? '-',
            badgeColor: statusColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _student.fullName,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: headline),
                ),
                const SizedBox(height: 2),
                Text(
                  'S/O ${_student.fatherOrGuardianName} • Adm #${_student.admissionNumber}',
                  style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusColor),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStrikeOffSection(
    BuildContext context,
    Color surface,
    Color border,
    Color headline,
    Color muted,
  ) {
    if (!_isAdmin) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppTheme.brandSoftBg(context),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.admin_panel_settings_rounded, size: 22, color: AppTheme.brand(context)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Head Teacher (Admin) Only',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: headline),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dakhil Kharij status actions (Strike Off and Re-Admission) are managed exclusively by the Head Teacher (Admin). Staff members can view records and export official PDF reports.',
                    style: TextStyle(fontSize: 12.5, height: 1.4, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final isDark = AppTheme.isDark(context);
    final danger = isDark ? const Color(0xFFFB7185) : const Color(0xFFDC2626);
    final dangerSoft = isDark ? const Color(0xFF3A1A1F) : const Color(0xFFFEF2F2);
    final canvas = AppTheme.canvas(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card 1: Official Reason Selection (Samsung One UI 24px borderless squircle)
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: dangerSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.person_remove_rounded, size: 20, color: danger),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Strike Off from Register',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: headline, letterSpacing: -0.2),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Select the official KP E&SED withdrawal reason',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...List.generate(_kpkStruckOffReasons.length, (idx) {
                final item = _kpkStruckOffReasons[idx];
                final title = item['title']!;
                final urdu = item['urdu']!;
                final selected = _selectedReason == title;
                final isLast = idx == _kpkStruckOffReasons.length - 1;
                return Column(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedReason = title;
                          if (title == 'Other Official Reason') {
                            _customReasonCtrl.clear();
                          } else {
                            _customReasonCtrl.text = title;
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          color: selected ? dangerSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                              size: 20,
                              color: selected ? danger : muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                      color: selected ? danger : headline,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    urdu,
                                    style: TextStyle(fontSize: 11.5, color: muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!isLast)
                      Divider(height: 1, indent: 44, color: border.withValues(alpha: 0.45)),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Card 2: Register Remark, Effective Date & Confirmation (Samsung One UI 24px squircle)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Register & Dakhil Kharij Remark',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _customReasonCtrl,
                maxLines: 2,
                minLines: 1,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: headline),
                decoration: InputDecoration(
                  hintText: 'Exact struck-off reason recorded in official registers...',
                  filled: true,
                  fillColor: canvas,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Effective Date Row
              InkWell(
                onTap: () => _pickDate(isReadmit: false),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: canvas,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_rounded, size: 17, color: danger),
                      const SizedBox(width: 10),
                      Text(
                        'Effective Date',
                        style: TextStyle(fontSize: 13.5, color: muted, fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('dd MMM yyyy').format(_effectiveDate),
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: headline),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, size: 18, color: muted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Subtle Register Impact Note
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: canvas,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 17, color: muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Remains in this month\'s register with hatched pattern after the effective date, removed from next month\'s active roll, and logged permanently in Dakhil Kharij.',
                        style: TextStyle(fontSize: 11.8, height: 1.4, color: muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Clean Confirmation Switch (NO PIN)
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                activeThumbColor: danger,
                title: Text(
                  'Confirm striking off ${_student.fullName}',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: headline),
                ),
                value: _confirmed,
                onChanged: (v) => setState(() => _confirmed = v),
              ),
              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _isSubmitting ? null : _submitStrikeOff,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.person_remove_rounded, size: 19),
                  label: Text(
                    _isSubmitting ? 'Processing...' : 'Confirm Strike Off',
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Shortcut to SLC if leaving with certificate
        InkWell(
          onTap: () => Get.to(() => SchoolLeavingCertificateView(initialStudent: _student)),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.workspace_premium_outlined, size: 20, color: Color(0xFFB45309)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Leaving with Certificate (SLC)?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: headline)),
                      Text('Issue an official School Leaving Certificate instead of striking off.', style: TextStyle(fontSize: 11, color: muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: muted),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadmissionSection(
    BuildContext context,
    Color surface,
    Color border,
    Color headline,
    Color muted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Historical Struck-Off Record Summary
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recorded Struck-Off Entry (Dakhil Kharij)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF991B1B)),
              ),
              const SizedBox(height: 6),
              Text(
                'Previous Admission No: #${_student.admissionNumber}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF7F1D1D)),
              ),
              if ((_extInfo?.leavingDate ?? '').isNotEmpty)
                Text(
                  'Struck-Off Date: ${_extInfo!.leavingDate}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF7F1D1D)),
                ),
              if ((_extInfo?.leavingReason ?? '').isNotEmpty)
                Text(
                  'Remarks: ${_extInfo!.leavingReason}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF7F1D1D)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (StudentRepository.isAlreadyReadmitted(_extInfo)) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.verified_rounded, size: 20, color: Color(0xFF1D4ED8)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Already Re-admitted (دوبارہ داخلہ مکمل)',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        StudentRepository.extractReadmittedNewAdmNo(_extInfo) != null
                            ? 'This student is already active under New Admission #${StudentRepository.extractReadmittedNewAdmNo(_extInfo)}. This previous struck-off Dakhil Kharij entry is permanently closed.'
                            : 'This student has already been re-admitted under a new Admission Number. This previous struck-off entry is permanently closed.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else
        // KPK Re-Admission Card (Always issues a NEW Admission Number)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: Color(0xFF16A34A)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Re-Admit Student (دوبارہ داخلہ)',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: headline),
                        ),
                        Text(
                          'Assigns a NEW Dakhil Kharij / Admission Number as per KP rules',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (!_isAdmin)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 16, color: Color(0xFFB45309)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Only the Head Teacher (Admin) can approve re-admission and issue a new Admission Number.',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Text('New Admission / Dakhil Kharij No *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted)),
                const SizedBox(height: 5),
                TextField(
                  controller: _newAdmNoCtrl,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: headline),
                  decoration: InputDecoration(
                    hintText: 'e.g. 1045',
                    filled: true,
                    fillColor: AppTheme.canvas(context),
                    prefixIcon: const Icon(Icons.numbers_rounded, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),

                Text('Class for Re-Admission *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted)),
                const SizedBox(height: 5),
                DropdownButtonFormField<ClassesData>(
                  initialValue: _targetClass,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppTheme.canvas(context),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: _attCtrl.classesList
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))))
                      .toList(),
                  onChanged: (cls) async {
                    if (cls == null) return;
                    final secs = await _studentsCtrl.studentRepository.getSections(cls.id, schoolId: _student.schoolId);
                    if (mounted) {
                      setState(() {
                        _targetClass = cls;
                        _targetSection = secs.firstOrNull;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),

                InkWell(
                  onTap: () => _pickDate(isReadmit: true),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.canvas(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF16A34A)),
                        const SizedBox(width: 8),
                        Text('Re-Admission Date:', style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        Text(
                          DateFormat('dd MMM yyyy').format(_readmitDate),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: headline),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  'Re-Admission Remarks (Optional • کیفیت)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _kpkReadmitPresets.map((preset) {
                    return ActionChip(
                      label: Text(preset, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppTheme.canvas(context),
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _readmitRemarksCtrl.text = preset;
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _readmitRemarksCtrl,
                  maxLines: 2,
                  style: TextStyle(fontSize: 13, color: headline),
                  decoration: InputDecoration(
                    hintText: 'e.g. Father written application approved by Head Teacher',
                    hintStyle: TextStyle(fontSize: 12, color: muted),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isSubmitting ? null : _submitReadmission,
                    icon: _isSubmitting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.how_to_reg_rounded, size: 18),
                    label: Text(
                      _isSubmitting ? 'Re-Admitting...' : 'Re-Admit with New Admission No',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlcIssuedSection(
    BuildContext context,
    Color surface,
    Color border,
    Color headline,
    Color muted,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD97706), size: 22),
              const SizedBox(width: 8),
              Text('School Leaving Certificate Issued', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: headline)),
            ],
          ),
          const SizedBox(height: 8),
          if ((_extInfo?.slcNumber ?? '').isNotEmpty)
            Text('Certificate No: ${_extInfo!.slcNumber}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: headline)),
          if ((_extInfo?.leavingDate ?? '').isNotEmpty)
            Text('Leaving Date: ${_extInfo!.leavingDate}', style: TextStyle(fontSize: 12, color: muted)),
          if ((_extInfo?.leavingReason ?? '').isNotEmpty)
            Text('Reason: ${_extInfo!.leavingReason}', style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () => Get.to(() => SchoolLeavingCertificateView(initialStudent: _student)),
              icon: const Icon(Icons.article_outlined, size: 18),
              label: const Text('Open School Leaving Certificate', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}
