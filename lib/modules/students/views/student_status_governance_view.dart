import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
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
    final initial = isReadmit ? _readmitDate : _effectiveDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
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
    final finalReason = _customReasonCtrl.text.trim();

    if (finalReason.isEmpty) {
      Get.snackbar(
        'Reason Required',
        'Please select or type the exact official struck-off reason.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFFEF3C7),
        colorText: const Color(0xFF92400E),
      );
      return;
    }

    if (!_confirmed) {
      Get.snackbar(
        'Confirmation Needed',
        'Please check the confirmation box before striking off this student.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFFEF3C7),
        colorText: const Color(0xFF92400E),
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
      await _studentsCtrl.loadStudents();
      await _attCtrl.loadStudentsAndAttendance();
      if (Get.isRegistered<PdfReportsController>()) {
        await Get.find<PdfReportsController>().refreshReportPeriodSummary();
      }
      if (!mounted) return;
      Get.back(result: true);
      Get.snackbar(
        'Student Struck Off',
        '${_student.fullName} has been recorded as Struck Off with remark in the register & Dakhil Kharij.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFFEE2E2),
        colorText: const Color(0xFF991B1B),
      );
    } catch (e) {
      Get.snackbar('Action Failed', e.toString().replaceAll('Exception: ', ''), snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitReadmission() async {
    if (!_isAdmin) return;
    final newAdm = _newAdmNoCtrl.text.trim();
    if (newAdm.isEmpty) {
      Get.snackbar('Admission No Required', 'Please enter a new Dakhil Kharij / Admission Number.', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    if (_targetClass == null || _targetSection == null) {
      Get.snackbar('Class Required', 'Please select a class for re-admission.', snackPosition: SnackPosition.BOTTOM);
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
      await _studentsCtrl.loadStudents();
      await _attCtrl.loadStudentsAndAttendance();
      if (Get.isRegistered<PdfReportsController>()) {
        await Get.find<PdfReportsController>().refreshReportPeriodSummary();
      }
      if (!mounted) return;
      Get.back(result: true);
      Get.snackbar(
        'Student Re-Admitted',
        '${newStudent.fullName} re-admitted with NEW Admission #${newStudent.admissionNumber} (previous struck-off entry preserved in Dakhil Kharij).',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFDCFCE7),
        colorText: const Color(0xFF166534),
      );
    } catch (e) {
      Get.snackbar('Re-Admission Failed', e.toString().replaceAll('Exception: ', ''), snackPosition: SnackPosition.BOTTOM);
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Official KPK Reason Selector Card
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
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.person_remove_rounded, size: 18, color: Color(0xFFDC2626)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Strike Off from Register (خارج از رجسٹر)',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: headline),
                        ),
                        Text(
                          'Select the official KP E&SED reason for removal',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              ..._kpkStruckOffReasons.map((item) {
                final title = item['title']!;
                final urdu = item['urdu']!;
                final selected = _selectedReason == title;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: selected ? const Color(0xFFFEF2F2) : AppTheme.canvas(context),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: selected ? const Color(0xFFDC2626) : border,
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                            size: 18,
                            color: selected ? const Color(0xFFDC2626) : muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                    color: selected ? const Color(0xFF991B1B) : headline,
                                  ),
                                ),
                                Text(
                                  urdu,
                                  style: TextStyle(fontSize: 10.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              const SizedBox(height: 6),
              Text(
                'Exact Reason Recorded in Register & Dakhil Kharij *',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 5),
              TextField(
                controller: _customReasonCtrl,
                maxLines: 2,
                minLines: 1,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: headline),
                decoration: InputDecoration(
                  hintText: 'Edit or type exact struck-off reason for reports & Dakhil Kharij...',
                  filled: true,
                  fillColor: AppTheme.canvas(context),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),

              // Effective Date picker
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _pickDate(isReadmit: false),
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
                      const Icon(Icons.calendar_month_rounded, size: 17, color: Color(0xFFDC2626)),
                      const SizedBox(width: 8),
                      Text('Effective Strike-Off Date:', style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(
                        DateFormat('dd MMM yyyy').format(_effectiveDate),
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: headline),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Register impact note
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Text(
                  '• Student stays in this month\'s attendance register with the selected remark.\n'
                  '• Automatically removed from active roll numbers starting next month.\n'
                  '• Permanent withdrawal entry is logged in the Dakhil Kharij Register.',
                  style: TextStyle(fontSize: 11, height: 1.4, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                ),
              ),
              const SizedBox(height: 8),

              // Simple Confirmation Checkbox (NO PIN)
              InkWell(
                onTap: () => setState(() => _confirmed = !_confirmed),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  children: [
                    Checkbox(
                      value: _confirmed,
                      activeColor: const Color(0xFFDC2626),
                      onChanged: (v) => setState(() => _confirmed = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        'I confirm striking off ${_student.fullName} from the class register.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: headline),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _isSubmitting ? null : _submitStrikeOff,
                  icon: _isSubmitting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.person_remove_rounded, size: 18),
                  label: Text(
                    _isSubmitting ? 'Processing...' : 'Confirm Strike Off',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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
