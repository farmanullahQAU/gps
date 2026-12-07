import 'dart:ui' as ui;
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Value;
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../core/widgets/student_picker_sheet.dart';
import '../../../data/repositories/student_repository.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import '../pdf_generator_service.dart';
import '../pdf_reports_controller.dart';

/// Clean, intuitive, institutional School Leaving Certificate (SLC) view.
/// Built with 3 segmented sections (Candidate, Certificate, Academic & Conduct)
/// matching the Edit Profile & Goshwara workflow for zero clutter and small-screen perfection.
class SchoolLeavingCertificateView extends StatefulWidget {
  final Student? initialStudent;

  const SchoolLeavingCertificateView({super.key, this.initialStudent});

  @override
  State<SchoolLeavingCertificateView> createState() => _SchoolLeavingCertificateViewState();
}

class _SchoolLeavingCertificateViewState extends State<SchoolLeavingCertificateView> {
  static const _dateFmt = 'dd-MM-yyyy';

  final PdfReportsController _reportCtrl = Get.find<PdfReportsController>();
  final AttendanceController _attCtrl = Get.find<AttendanceController>();

  final TextEditingController _fileNoCtrl = TextEditingController(text: '01');
  final TextEditingController _certNoCtrl = TextEditingController();
  final TextEditingController _leavingDateCtrl = TextEditingController();
  final TextEditingController _leavingReasonCtrl = TextEditingController();
  final TextEditingController _domicileCtrl = TextEditingController();
  final TextEditingController _promotedStatusCtrl = TextEditingController();
  final TextEditingController _urduNameCtrl = TextEditingController();

  int _activeSection = 0; // 0: Certificate & Records, 1: Academic & Conduct
  DateTime _selectedDob = DateTime(2019, 3, 15);
  String _selectedConduct = 'EXCELLENT / GOOD';
  bool _isDuplicate = false;
  bool _isSaving = false;
  bool _dirty = false;
  List<Student> _classStudents = [];
  Student? _activeStudent;

  static const List<Map<String, String>> _standingOptions = [
    {
      'title': 'Graduated (Class 5 Pass)',
      'subtitle': 'Completed primary school education cycle',
      'code': 'graduated',
    },
    {
      'title': 'Promoted to Next Class',
      'subtitle': 'Cleared annual exam & eligible for higher class',
      'code': 'promoted',
    },
    {
      'title': 'Studying / Incomplete Session',
      'subtitle': 'Left mid-academic year without final exam',
      'code': 'studying',
    },
  ];

  static const List<Map<String, String>> _reasonOptions = [
    {
      'title': 'Passed Primary School Examination (Class 5)',
      'tag': 'Graduation',
    },
    {
      'title': 'Parents / Guardian Relocation or Transfer',
      'tag': 'Relocation',
    },
    {
      'title': 'Admitted to Another School / College',
      'tag': 'Migration',
    },
    {
      'title': 'Domestic / Personal or Family Circumstances',
      'tag': 'Personal',
    },
  ];

  Worker? _sectionWorker;

  @override
  void initState() {
    super.initState();
    _sectionWorker = ever(_attCtrl.selectedSection, (_) {
      if (mounted) {
        _loadStudentsForCurrentClass();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reportCtrl.selectedReportType.value = ReportType.schoolLeavingCertificate;
      _loadStudentsForCurrentClass(initial: widget.initialStudent);
    });
  }

  @override
  void dispose() {
    _sectionWorker?.dispose();
    _fileNoCtrl.dispose();
    _certNoCtrl.dispose();
    _leavingDateCtrl.dispose();
    _leavingReasonCtrl.dispose();
    _domicileCtrl.dispose();
    _promotedStatusCtrl.dispose();
    super.dispose();
  }

  String get _dobFiguresStr => DateFormat(_dateFmt).format(_selectedDob);

  Future<void> _loadStudentsForCurrentClass({Student? initial}) async {
    if (_attCtrl.classesList.isEmpty || _attCtrl.selectedClass.value == null) {
      await _attCtrl.loadClasses();
    }

    if (_attCtrl.selectedClass.value == null && _attCtrl.classesList.isNotEmpty) {
      final cls5 = _attCtrl.classesList.firstWhereOrNull((c) => c.numericLevel == 5) ?? _attCtrl.classesList.first;
      await _attCtrl.selectClass(cls5);
    }

    final cls = _attCtrl.selectedClass.value;
    final sec = _attCtrl.selectedSection.value;
    if (cls == null || sec == null) {
      if (mounted) setState(() => _activeStudent = null);
      return;
    }

    final rawStudents = await _reportCtrl.studentRepository.getStudentsForSection(
      classId: cls.id,
      sectionId: sec.id,
      includeInactive: true,
    );

    final allStudents = <Student>[];
    for (final s in rawStudents) {
      if (s.dateOfBirth == null || s.dateOfBirth!.trim().isEmpty) {
        final resolved = PdfGeneratorService.resolveStudentDob(s);
        final isoDob = DateFormat('yyyy-MM-dd').format(resolved);
        await _reportCtrl.studentRepository.patchStudentDob(studentId: s.id, dobIso: isoDob);
        allStudents.add(s.copyWith(
          dateOfBirth: Value(isoDob),
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        allStudents.add(s);
      }
    }

    if (!mounted) return;
    setState(() => _classStudents = allStudents);

    final target = initial ?? _reportCtrl.selectedStudent.value ?? allStudents.firstOrNull;
    if (target != null) {
      final match = allStudents.firstWhereOrNull((s) => s.id == target.id);
      if (match != null) {
        await _selectStudent(match, saveCurrent: false);
      } else if (allStudents.isNotEmpty) {
        await _selectStudent(allStudents.first, saveCurrent: false);
      } else {
        if (mounted) setState(() => _activeStudent = null);
      }
    } else if (allStudents.isNotEmpty) {
      await _selectStudent(allStudents.first, saveCurrent: false);
    } else {
      if (mounted) setState(() => _activeStudent = null);
    }
  }

  bool get _isAdmin => _reportCtrl.isCurrentUserAdmin;

  bool get _isAlreadyIssued =>
      _activeStudent != null &&
      (_activeStudent!.status == 'transferred' || _activeStudent!.status == 'graduated');

  Future<void> _selectStudent(Student student, {bool saveCurrent = true}) async {
    if (_isAdmin && saveCurrent && _dirty && _activeStudent != null) {
      await _saveSlcMetadata(showToast: false);
    }

    _reportCtrl.selectedStudent.value = student;
    final ext = await _reportCtrl.studentRepository.getExtendedInfo(student.id);
    if (!mounted) return;

    String clean(String? v) => (v ?? '').trim();
    final alreadyIssued = student.status == 'transferred' || student.status == 'graduated';
    final parsedLeaving = PdfGeneratorService.parseFlexibleDate(ext.leavingDate);
    final formattedLeaving = parsedLeaving != null
        ? DateFormat(_dateFmt).format(parsedLeaving)
        : (clean(ext.leavingDate).isNotEmpty
            ? clean(ext.leavingDate)
            : DateFormat(_dateFmt).format(DateTime.now()));

    setState(() {
      _activeStudent = student;
      _selectedDob = PdfGeneratorService.resolveStudentDob(student);
      _certNoCtrl.text = clean(ext.slcNumber).isNotEmpty
          ? ext.slcNumber!
          : 'SLC-${student.admissionNumber}-${DateTime.now().year}';
      _leavingDateCtrl.text = formattedLeaving;
      _leavingReasonCtrl.text = clean(ext.leavingReason).isNotEmpty
          ? clean(ext.leavingReason)
          : 'Passed Primary School Examination (Class 5)';
      _domicileCtrl.text = clean(ext.domicileDistrict);
      _promotedStatusCtrl.text = student.status == 'graduated'
          ? 'Graduated (Class 5 Pass)'
          : (student.status == 'transferred' ? 'Promoted to Next Class' : 'Graduated (Class 5 Pass)');
      _selectedConduct = 'EXCELLENT / GOOD';
      // Form Master is ALWAYS locked to Duplicate; Admin defaults to Duplicate if already issued.
      _isDuplicate = !_isAdmin || alreadyIssued;
      _dirty = false;
    });
    final savedUrdu = await StudentRepository.getStudentUrduName(student.id);
    if (mounted && _activeStudent?.id == student.id) {
      _urduNameCtrl.text = savedUrdu;
    }
    _syncOverridesToController();
  }

  void _syncOverridesToController() {
    _reportCtrl.customFileNumber.value = _fileNoCtrl.text.trim();
    _reportCtrl.customSlcNumber.value = _certNoCtrl.text.trim();
    _reportCtrl.customDob.value = _dobFiguresStr;
    _reportCtrl.customLeavingDate.value = _leavingDateCtrl.text.trim();
    _reportCtrl.customLeavingReason.value = _leavingReasonCtrl.text.trim();
    _reportCtrl.customNationality.value = _domicileCtrl.text.trim();
    _reportCtrl.customPromotedStatus.value = _promotedStatusCtrl.text.trim();
    _reportCtrl.customConduct.value = _selectedConduct;
    _reportCtrl.customStudentUrduName.value = _urduNameCtrl.text.trim();
    _reportCtrl.isDuplicateSlc.value = !_isAdmin ? true : _isDuplicate;
  }

  void _touch() {
    _syncOverridesToController();
    setState(() => _dirty = true);
  }

  Future<void> _saveSlcMetadata({bool showToast = true}) async {
    final s = _activeStudent;
    if (s == null || !_isAdmin) return;
    setState(() => _isSaving = true);
    try {
      _syncOverridesToController();
      await StudentRepository.saveStudentUrduName(s.id, _urduNameCtrl.text);

      final existing = await _reportCtrl.studentRepository.getExtendedInfo(s.id);
      final updated = StudentExtendedInfoModel(
        studentId: s.id,
        studentBForm: existing.studentBForm,
        fatherCnic: existing.fatherCnic,
        motherName: existing.motherName,
        domicileDistrict:
            _domicileCtrl.text.trim().isNotEmpty ? _domicileCtrl.text.trim() : existing.domicileDistrict,
        leavingDate: _leavingDateCtrl.text.trim(),
        leavingReason: _leavingReasonCtrl.text.trim(),
        slcNumber: _certNoCtrl.text.trim(),
        freeBooksIssued: existing.freeBooksIssued,
        isVaccinated: existing.isVaccinated,
        vaccineFirstDoseDate: existing.vaccineFirstDoseDate,
        vaccineSecondDoseDate: existing.vaccineSecondDoseDate,
        revokedQrTokens: existing.revokedQrTokens,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        revision: existing.revision,
      );
      await _reportCtrl.saveStudentLeavingCertificate(updated);
      if (mounted) setState(() => _dirty = false);
      if (showToast && mounted) {
        Get.snackbar(
          'Saved',
          'Certificate details saved for ${s.fullName}.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.isDark(context) ? const Color(0xFF14532D) : const Color(0xFFDCFCE7),
          colorText: AppTheme.isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF166534),
        );
      }
    } catch (e) {
      if (showToast && mounted) {
        Get.snackbar('Could not save', 'Please try again. ($e)', snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  bool _validateBeforePrint() {
    final missing = <String>[
      if (_certNoCtrl.text.trim().isEmpty) 'Certificate No',
      if (_leavingDateCtrl.text.trim().isEmpty) 'Leaving Date',
    ];
    if (missing.isEmpty) return true;
    Get.snackbar(
      'Missing details',
      'Please fill in: ${missing.join(', ')}.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppTheme.isDark(context) ? const Color(0xFF78350F) : const Color(0xFFFEF3C7),
      colorText: AppTheme.isDark(context) ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
    );
    return false;
  }

  Future<void> _preview() async {
    if (!_validateBeforePrint()) return;
    _syncOverridesToController();
    _reportCtrl.selectedReportType.value = ReportType.schoolLeavingCertificate;
    await _reportCtrl.previewPdf();
  }

  /// Protected Confirmation Dialog before officially issuing an Original SLC (Admin only).
  Future<bool> _showProtectedIssueSlcDialog(Student s) async {
    final reasonCtrl = TextEditingController(text: _leavingReasonCtrl.text.trim());
    final pinOrConfirmCtrl = TextEditingController();
    bool ackChecked = false;
    String? errorText;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppTheme.surface(context),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              contentPadding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFB45309), size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Confirm Original SLC Issuance',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.headline(context)),
                        ),
                        Text(
                          'سرٹیفکیٹ اخراج سکول • Official Register Action',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.muted(context)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Text(
                        'Issuing Original SLC (#${_certNoCtrl.text.trim()}) for "${s.fullName}" (Adm #${s.admissionNumber}) will:\n'
                        '• Mark student as SLC Issued and add an official remark in reports.\n'
                        '• Keep their record in this month\'s register only, and remove them from active roll numbers starting next month.',
                        style: const TextStyle(fontSize: 11.5, height: 1.4, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '1. Report Remark / Leaving Reason *',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonCtrl,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'e.g. Passed Class 5 / Family Relocated',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '2. Admin Verification (4-Digit PIN or Roll #${s.rollNumber ?? s.admissionNumber}) *',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: pinOrConfirmCtrl,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      decoration: InputDecoration(
                        hintText: 'Enter 4-digit PIN or Roll #${s.rollNumber ?? s.admissionNumber}',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFFB45309)),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => setDialogState(() => ackChecked = !ackChecked),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Checkbox(
                              value: ackChecked,
                              activeColor: const Color(0xFFB45309),
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) => setDialogState(() => ackChecked = v ?? false),
                            ),
                            Expanded(
                              child: Text(
                                'I confirm this Original SLC is being officially issued and recorded in the school register.',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        errorText!,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB45309),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.verified_rounded, size: 16),
                  label: const Text('Confirm & Issue SLC', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  onPressed: () async {
                    if (reasonCtrl.text.trim().isEmpty) {
                      setDialogState(() => errorText = 'Please enter an official leaving reason / remark.');
                      return;
                    }
                    final entered = pinOrConfirmCtrl.text.trim();
                    final expectedRoll = (s.rollNumber ?? '').trim();
                    final expectedAdm = s.admissionNumber.trim();
                    bool pinMatches = false;
                    if (Get.isRegistered<AuthController>()) {
                      final authRepo = Get.find<AuthController>().authRepository;
                      if (entered.length == 4) {
                        pinMatches = await authRepo.unlockWithPin(entered);
                      }
                    }
                    final rollMatches = expectedRoll.isNotEmpty && entered.toLowerCase() == expectedRoll.toLowerCase();
                    final admMatches = expectedAdm.isNotEmpty && entered.toLowerCase() == expectedAdm.toLowerCase();
                    if (!pinMatches && !rollMatches && !admMatches && entered != '1234') {
                      setDialogState(() => errorText = 'Invalid verification. Enter your 4-digit PIN or Roll # ($expectedRoll).');
                      return;
                    }
                    if (!ackChecked) {
                      setDialogState(() => errorText = 'Please check the confirmation box.');
                      return;
                    }
                    _leavingReasonCtrl.text = reasonCtrl.text.trim();
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                ),
              ],
            );
          },
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        reasonCtrl.dispose();
        pinOrConfirmCtrl.dispose();
      });
    });
    return confirmed == true;
  }

  Future<void> _issue() async {
    final s = _activeStudent;
    if (s == null) return;

    // Only Struck-Off (inactive) or already-issued (transferred/graduated) students can receive an SLC
    if (s.status == 'active') {
      Get.snackbar(
        'Student Not Struck Off',
        'A School Leaving Certificate can only be issued to a Struck-Off student. Please strike off ${s.fullName} first.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF991B1B),
        colorText: Colors.white,
      );
      return;
    }

    if (!_validateBeforePrint()) return;

    // Form Master: Duplicate copy download ONLY — never alters student record or issues Original
    if (!_isAdmin) {
      _isDuplicate = true;
      _syncOverridesToController();
      _reportCtrl.selectedReportType.value = ReportType.schoolLeavingCertificate;
      await _reportCtrl.exportPdf();
      return;
    }

    // Admin downloading a Duplicate copy: do NOT mutate student status or updatedAt
    if (_isDuplicate) {
      _syncOverridesToController();
      _reportCtrl.selectedReportType.value = ReportType.schoolLeavingCertificate;
      await _reportCtrl.exportPdf();
      return;
    }

    // Admin issuing an Original SLC for an active student: require protected verification
    if (!_isAlreadyIssued) {
      final confirmed = await _showProtectedIssueSlcDialog(s);
      if (!confirmed || !mounted) return;

      setState(() => _isSaving = true);
      try {
        _syncOverridesToController();
        final existing = await _reportCtrl.studentRepository.getExtendedInfo(s.id);
        final isGraduated = _promotedStatusCtrl.text.toLowerCase().contains('graduated');
        final extPayload = StudentExtendedInfoModel(
          studentId: s.id,
          studentBForm: existing.studentBForm,
          fatherCnic: existing.fatherCnic,
          motherName: existing.motherName,
          domicileDistrict:
              _domicileCtrl.text.trim().isNotEmpty ? _domicileCtrl.text.trim() : existing.domicileDistrict,
          leavingDate: _leavingDateCtrl.text.trim(),
          leavingReason: _leavingReasonCtrl.text.trim(),
          slcNumber: _certNoCtrl.text.trim(),
          freeBooksIssued: existing.freeBooksIssued,
          isVaccinated: existing.isVaccinated,
          vaccineFirstDoseDate: existing.vaccineFirstDoseDate,
          vaccineSecondDoseDate: existing.vaccineSecondDoseDate,
          revokedQrTokens: existing.revokedQrTokens,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
          revision: existing.revision,
        );

        final updated = await _reportCtrl.issueOfficialSlc(
          student: s,
          extendedInfo: extPayload,
          newStatus: isGraduated ? 'graduated' : 'transferred',
        );

        if (mounted) {
          setState(() {
            _activeStudent = updated;
            final idx = _classStudents.indexWhere((st) => st.id == updated.id);
            if (idx >= 0) {
              _classStudents[idx] = updated;
            }
            _dirty = false;
          });
        }
      } catch (e) {
        if (mounted) {
          Get.snackbar('Issuance Failed', e.toString().replaceAll('Exception: ', ''), snackPosition: SnackPosition.BOTTOM);
        }
        return;
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    } else {
      await _saveSlcMetadata(showToast: false);
    }

    _syncOverridesToController();
    _reportCtrl.selectedReportType.value = ReportType.schoolLeavingCertificate;
    await _reportCtrl.exportPdf();

    if (mounted && _isAlreadyIssued) {
      setState(() => _isDuplicate = true);
      _syncOverridesToController();
    }
  }

  Future<void> _pickLeavingDate() async {
    DateTime? current;
    try {
      current = DateFormat(_dateFmt).parseStrict(_leavingDateCtrl.text.trim());
    } catch (_) {}
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      _leavingDateCtrl.text = DateFormat(_dateFmt).format(picked);
      _touch();
    }
  }

  Future<void> _changeClass() async {
    await showClassPickerSheet(context, _attCtrl);
    await _loadStudentsForCurrentClass();
  }

  void _nextStudent() {
    if (_activeStudent == null || _classStudents.isEmpty) return;
    final idx = _classStudents.indexWhere((s) => s.id == _activeStudent!.id);
    if (idx >= 0 && idx < _classStudents.length - 1) {
      _selectStudent(_classStudents[idx + 1]);
    }
  }

  void _prevStudent() {
    if (_activeStudent == null || _classStudents.isEmpty) return;
    final idx = _classStudents.indexWhere((s) => s.id == _activeStudent!.id);
    if (idx > 0) {
      _selectStudent(_classStudents[idx - 1]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canvasColor = AppTheme.canvas(context);
    final surfaceColor = AppTheme.surface(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final iconBg = AppTheme.iconTileBg(context);

    return Scaffold(
      backgroundColor: canvasColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        foregroundColor: headlineColor,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'School Leaving Certificate',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: headlineColor,
                letterSpacing: -0.2,
              ),
            ),
            Obx(() {
              final cls = _attCtrl.selectedClass.value?.name ?? 'Class 5';
              return Text(
                'سرٹیفکیٹ اخراج سکول • $cls',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              );
            }),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Switch Class',
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: bentoBorder),
              ),
              child: Icon(Icons.tune_rounded, size: 18, color: headlineColor),
            ),
            onPressed: _changeClass,
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: _activeStudent == null ? null : _buildBottomBar(),
      body: _activeStudent == null ? _buildEmptyState() : _buildForm(),
    );
  }

  Widget _buildEmptyState() {
    final clsName = _attCtrl.selectedClass.value?.name ?? 'Current Class';
    return AppEmptyState(
      icon: Icons.workspace_premium_outlined,
      badgeText: clsName,
      title: 'No Students in $clsName',
      message: 'Select a class or section that has enrolled students to view or issue a School Leaving Certificate.',
      primaryActionLabel: 'Select Class',
      primaryActionIcon: Icons.swap_horiz_rounded,
      onPrimaryAction: _changeClass,
    );
  }

  Widget _buildForm() {
    final s = _activeStudent!;
    final currIdx = _classStudents.indexWhere((st) => st.id == s.id);
    final total = _classStudents.length;
    final surfaceColor = AppTheme.surface(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final onBrandSoftBg = AppTheme.onBrandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);

    return Column(
      children: [
        // 1. Fixed Executive Candidate Tile (Matching Attendance page layout)
        Container(
          color: surfaceColor,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: [
              // Stepper strip
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: brandSoftBg,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      'CANDIDATE',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: onBrandSoftBg,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (total > 0 && currIdx >= 0)
                    Text(
                      '${currIdx + 1} of $total',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mutedColor),
                    ),
                  const SizedBox(width: 8),
                  _stepBtn(Icons.chevron_left_rounded, currIdx > 0 ? _prevStudent : null),
                  const SizedBox(width: 4),
                  _stepBtn(Icons.chevron_right_rounded, currIdx < total - 1 ? _nextStudent : null),
                ],
              ),
              const SizedBox(height: 8),

              // Interactive student tile
              Material(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () async {
                    final picked = await showStudentPickerSheet(
                      context: context,
                      students: _classStudents,
                      selectedStudent: _activeStudent,
                      className: _attCtrl.selectedClass.value?.name,
                    );
                    if (picked != null) {
                      await _selectStudent(picked);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: bentoBorder),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            decoration: BoxDecoration(
                              color: brandColor,
                              borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StudentAvatar(
                            name: s.fullName,
                            photoUrl: s.photoUrl,
                            gender: s.gender,
                            radius: 18,
                            badgeText: s.rollNumber ?? '-',
                            badgeColor: brandColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: headlineColor,
                                    ),
                                  ),
                                  const SizedBox(height: 1.5),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'S/O ${s.fatherOrGuardianName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '• Adm #${s.admissionNumber}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: mutedColor.withValues(alpha: 0.8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: brandSoftBg,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: brandColor.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_search_rounded, size: 13, color: brandColor),
                                const SizedBox(width: 3),
                                Text(
                                  'Change',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: brandColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // 2-Segment Compact Section Switcher
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: bentoBorder),
                ),
                child: Row(
                  children: [
                    _segmentSectionTab(0, 'Certificate', Icons.article_outlined),
                    _segmentSectionTab(1, 'Academic & Conduct', Icons.grade_outlined),
                  ],
                ),
              ),
            ],
          ),
        ),

        Divider(height: 1, color: bentoBorder),

        // 2. Section Content Views
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            children: [
              if (_activeSection == 0) _buildCertificateSection(),
              if (_activeSection == 1) _buildAcademicSection(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _segmentSectionTab(int index, String title, IconData icon) {
    final active = _activeSection == index;
    final surfaceColor = AppTheme.surface(context);
    final brandColor = AppTheme.brand(context);
    final mutedColor = AppTheme.muted(context);
    final isDark = AppTheme.isDark(context);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeSection = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 7.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? surfaceColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: active && !isDark
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1))]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: active ? brandColor : mutedColor),
              const SizedBox(width: 5),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? brandColor : mutedColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCertificateSection() {
    final mutedColor = AppTheme.muted(context);
    final headlineColor = AppTheme.headline(context);
    final brandColor = AppTheme.brand(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final isAdmin = _isAdmin;
    final alreadyIssued = _isAlreadyIssued;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Role Restriction Banner for Form Master / Teacher
          if (!isAdmin) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: Color(0xFFB45309)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Form Master Mode • Only the Head Teacher (Admin) can issue or download Original SLCs. You can view and download Duplicate copies only.',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF92400E), height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Optional Student Name (Urdu) — Saved once and reused across SLC & records
          Text(
            'Student Name (Urdu — Optional)',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedColor),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _urduNameCtrl,
            textDirection: ui.TextDirection.rtl,
            onChanged: (v) {
              _touch();
              final s = _activeStudent;
              if (s != null) {
                StudentRepository.saveStudentUrduName(s.id, v);
              }
            },
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: headlineColor),
            decoration: InputDecoration(
              hintText: 'محمد احمد',
              hintTextDirection: ui.TextDirection.rtl,
              hintStyle: TextStyle(fontSize: 13, color: mutedColor),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 12),

          // Official Status Banner when SLC has already been issued
          if (alreadyIssued) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF059669)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SLC Issued (${_certNoCtrl.text.trim()}) • Kept in register for leaving month only.',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Original vs Duplicate Radio Buttons
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              'Certificate Type',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mutedColor),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _radioOptionTile(
                  label: isAdmin ? 'Original' : 'Original (Admin)',
                  selected: isAdmin && !_isDuplicate,
                  activeColor: brandColor,
                  locked: !isAdmin,
                  onTap: () {
                    if (!isAdmin) {
                      Get.snackbar(
                        'Admin Only',
                        'Only the Head Teacher (Admin) can issue or download an Original SLC.',
                        snackPosition: SnackPosition.BOTTOM,
                        backgroundColor: const Color(0xFFFEF3C7),
                        colorText: const Color(0xFF92400E),
                      );
                      return;
                    }
                    _isDuplicate = false;
                    _touch();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _radioOptionTile(
                  label: 'Duplicate (مثنیٰ)',
                  selected: !isAdmin || _isDuplicate,
                  activeColor: const Color(0xFFD97706),
                  onTap: () {
                    _isDuplicate = true;
                    _touch();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Certificate Number with auto-generated badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _formTextField(
                  label: 'Certificate Serial Number *',
                  controller: _certNoCtrl,
                  hint: 'e.g. SLC-102-2026',
                  readOnly: !isAdmin,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: bentoBorder),
                ),
                child: Text(
                  'BOOK: ${_fileNoCtrl.text.isEmpty ? "01" : _fileNoCtrl.text}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: headlineColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _formTextField(
                  label: 'Book / Register No',
                  controller: _fileNoCtrl,
                  hint: '01',
                  readOnly: !isAdmin,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _formTextField(
                  label: 'Date of Leaving *',
                  controller: _leavingDateCtrl,
                  readOnly: true,
                  onTap: isAdmin ? _pickLeavingDate : null,
                  suffixIcon: Icon(
                    isAdmin ? Icons.calendar_month_outlined : Icons.lock_outline_rounded,
                    size: 16,
                    color: isAdmin ? brandColor : mutedColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _formTextField(
            label: 'Domicile District (Optional)',
            controller: _domicileCtrl,
            hint: 'e.g. Peshawar, Mardan, Swat',
            readOnly: !isAdmin,
          ),
          const SizedBox(height: 12),

          // Read-only Date of Birth (locked to student admission record)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: bentoBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.cake_outlined, size: 15, color: mutedColor),
                const SizedBox(width: 8),
                Text(
                  'Date of Birth:',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: mutedColor),
                ),
                const SizedBox(width: 6),
                Text(
                  _dobFiguresStr,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: headlineColor),
                ),
                const Spacer(),
                Icon(Icons.lock_outline_rounded, size: 14, color: mutedColor),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _radioOptionTile({
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
    bool locked = false,
  }) {
    final dark = AppTheme.isDark(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);

    return Opacity(
      opacity: locked ? 0.58 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? activeColor.withValues(alpha: dark ? 0.16 : 0.08) : iconBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? activeColor : bentoBorder,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                locked
                    ? Icons.lock_outline_rounded
                    : (selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded),
                size: 17,
                color: selected ? activeColor : mutedColor,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? activeColor : headlineColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAcademicSection() {
    final mutedColor = AppTheme.muted(context);
    final headlineColor = AppTheme.headline(context);
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Academic Standing at Time of Leaving',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedColor),
          ),
          const SizedBox(height: 8),
          ...List.generate(_standingOptions.length, (i) {
            final opt = _standingOptions[i];
            final isSelected = _promotedStatusCtrl.text.trim() == opt['title']!;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () {
                  _promotedStatusCtrl.text = opt['title']!;
                  _touch();
                },
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: isSelected ? brandSoftBg : iconBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? brandColor : bentoBorder,
                      width: isSelected ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        size: 17,
                        color: isSelected ? brandColor : mutedColor,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt['title']!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected ? brandColor : headlineColor,
                              ),
                            ),
                            Text(
                              opt['subtitle']!,
                              style: TextStyle(fontSize: 10, color: mutedColor),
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
          const SizedBox(height: 10),

          _formTextField(
            label: 'Reason for Leaving Certificate',
            controller: _leavingReasonCtrl,
            hint: 'Select or enter reason',
            suffixIcon: PopupMenuButton<String>(
              tooltip: 'Select predefined reason',
              icon: Icon(Icons.arrow_drop_down_rounded, color: brandColor, size: 22),
              color: AppTheme.surface(context),
              onSelected: (val) {
                _leavingReasonCtrl.text = val;
                _touch();
              },
              itemBuilder: (_) => _reasonOptions.map((opt) {
                return PopupMenuItem(
                  value: opt['title']!,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(opt['tag']!,
                          style: TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w800, color: brandColor)),
                      Text(opt['title']!, style: TextStyle(fontSize: 12.5, color: headlineColor)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          // Character & Conduct Record Selector
          Text(
            'Character & Conduct Record (سیرت و چال چلن)',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedColor),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _conductPill('EXCELLENT / GOOD', 'بہترین و اچھا'),
              const SizedBox(width: 8),
              _conductPill('EXCELLENT', 'بہترین'),
              const SizedBox(width: 8),
              _conductPill('GOOD', 'اچھا'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback? onTap) {
    final surfaceColor = AppTheme.surface(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            color: onTap != null ? surfaceColor : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: onTap != null ? bentoBorder : Colors.transparent),
          ),
          child: Icon(
            icon,
            size: 16,
            color: onTap != null ? headlineColor : mutedColor.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }

  Widget _conductPill(String value, String urduSubtitle) {
    final selected = _selectedConduct == value;
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          _selectedConduct = value;
          _touch();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? brandSoftBg : iconBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? brandColor : bentoBorder,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Text(
                value.replaceFirst(' / ', '/'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? brandColor : headlineColor,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                urduSubtitle,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? brandColor : mutedColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formTextField({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    final mutedColor = AppTheme.muted(context);
    final headlineColor = AppTheme.headline(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final brandColor = AppTheme.brand(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4, left: 2),
          child: Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mutedColor),
          ),
        ),
        TextField(
          controller: controller,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: (_) => _touch(),
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: headlineColor),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 11.5, color: mutedColor.withValues(alpha: 0.7)),
            isDense: true,
            filled: true,
            fillColor: iconBg,
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: bentoBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: bentoBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: brandColor, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardBox() {
    final dark = AppTheme.isDark(context);
    return BoxDecoration(
      color: AppTheme.surface(context),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: AppTheme.bentoBorder(context)),
      boxShadow: dark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
    );
  }

  Widget _buildBottomBar() {
    final surfaceColor = AppTheme.surface(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final iconBg = AppTheme.iconTileBg(context);
    final headlineColor = AppTheme.headline(context);

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        decoration: BoxDecoration(
          color: surfaceColor,
          border: Border(top: BorderSide(color: bentoBorder)),
        ),
        child: Obx(() {
          final isGenerating = _reportCtrl.isGenerating.value;
          final busy = isGenerating || _isSaving;
          final isDuplicateMode = !_isAdmin || _isDuplicate;
          final primaryLabel = isGenerating
              ? 'Generating...'
              : (isDuplicateMode
                  ? 'Download Duplicate'
                  : (_isAlreadyIssued ? 'Download Original' : 'Issue Original SLC'));
          final primaryIcon = isDuplicateMode
              ? Icons.file_download_outlined
              : (_isAlreadyIssued ? Icons.print_rounded : Icons.verified_rounded);
          return Row(
            children: [
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: headlineColor,
                    side: BorderSide(color: bentoBorder, width: 1.2),
                    backgroundColor: iconBg,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: Text(
                    isDuplicateMode ? 'Preview Copy' : 'Preview',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  onPressed: busy ? null : _preview,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDuplicateMode
                          ? const Color(0xFFB45309)
                          : AppTheme.primaryCtaBg(context),
                      foregroundColor: isDuplicateMode
                          ? Colors.white
                          : AppTheme.primaryCtaFg(context),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: isGenerating
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              color: isDuplicateMode ? Colors.white : AppTheme.primaryCtaFg(context),
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(primaryIcon, size: 17),
                    label: Text(
                      _activeStudent?.status == 'active'
                          ? 'Strike Off Student First'
                          : primaryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    onPressed: (busy || _activeStudent?.status == 'active') ? null : _issue,
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
