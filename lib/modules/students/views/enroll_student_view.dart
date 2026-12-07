import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/student_avatar.dart';
import '../students_controller.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import '../../pdf_reports/pdf_generator_service.dart';
import 'student_id_card_view.dart';

/// Unified, Professional Student Admission, Edit Profile & Secure Struck-Off Governance Screen
class EnrollStudentView extends StatefulWidget {
  final Student? studentToEdit;

  const EnrollStudentView({super.key, this.studentToEdit});

  @override
  State<EnrollStudentView> createState() => _EnrollStudentViewState();
}

class _EnrollStudentViewState extends State<EnrollStudentView> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _admissionCtrl;
  late TextEditingController _rollCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _fatherCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _bFormCtrl;
  late TextEditingController _fatherCnicCtrl;
  late TextEditingController _admissionDateCtrl;
  late TextEditingController _dobCtrl;
  late TextEditingController _firstDoseCtrl;
  late TextEditingController _secondDoseCtrl;
  late TextEditingController _slcCtrl;
  final TextEditingController _struckOffReasonCtrl = TextEditingController();

  String _gender = 'male';
  String _status = 'active'; // 'active', 'transferred', 'graduated', 'inactive'
  bool _isVaccinated = false;
  bool _isSubmitting = false;
  String? _photoPath;

  bool get isEditing => widget.studentToEdit != null;

  bool get _canEditIdentity {
    if (!isEditing) return true;
    if (!Get.isRegistered<AuthController>()) return true;
    final role = Get.find<AuthController>().currentUser.value?.role.toLowerCase() ?? '';
    return role != 'teacher' && role != 'staff';
  }

  @override
  void initState() {
    super.initState();
    final studentsCtrl = Get.find<StudentsController>();
    final s = widget.studentToEdit;

    if (s != null) {
      _admissionCtrl = TextEditingController(text: s.admissionNumber);
      _rollCtrl = TextEditingController(text: s.rollNumber ?? '');
      _nameCtrl = TextEditingController(text: s.fullName);
      _fatherCtrl = TextEditingController(text: s.fatherOrGuardianName);
      _bFormCtrl = TextEditingController(text: s.studentCnic ?? '');
      _fatherCnicCtrl = TextEditingController(text: s.fatherCnic ?? '');
      _admissionDateCtrl = TextEditingController(text: s.admissionDate);
      final parsedDob = PdfGeneratorService.parseFlexibleDate(s.dateOfBirth);
      _dobCtrl = TextEditingController(
        text: parsedDob != null ? DateFormat('dd-MM-yyyy').format(parsedDob) : (s.dateOfBirth ?? ''),
      );
      _firstDoseCtrl = TextEditingController(text: s.vaccineFirstDoseDate ?? '');
      _secondDoseCtrl = TextEditingController(text: s.vaccineSecondDoseDate ?? '');
      _slcCtrl = TextEditingController();
      _phoneCtrl = TextEditingController();

      _gender = s.gender.toLowerCase() == 'female' ? 'female' : 'male';
      _status = s.status;
      _isVaccinated = s.isVaccinated;
      _photoPath = s.photoUrl;

      studentsCtrl.studentRepository.getParentContact(s.id).then((parent) {
        if (mounted && parent != null && parent.phoneNumber.isNotEmpty) {
          _phoneCtrl.text = parent.phoneNumber;
        }
      });

      studentsCtrl.studentRepository.getExtendedInfo(s.id).then((ext) {
        if (mounted) {
          if ((ext.slcNumber ?? '').trim().isNotEmpty) {
            _slcCtrl.text = ext.slcNumber!.trim();
          }
          if ((ext.leavingReason ?? '').trim().isNotEmpty) {
            _struckOffReasonCtrl.text = ext.leavingReason!.trim();
          }
        }
      });
    } else {
      final count = studentsCtrl.students.length;
      final nextAdmNum = 'KPK-${DateTime.now().year}-${(count + 1).toString().padLeft(3, '0')}';
      final nextRoll = '${count + 1}';
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

      _admissionCtrl = TextEditingController(text: nextAdmNum);
      _rollCtrl = TextEditingController(text: nextRoll);
      _nameCtrl = TextEditingController();
      _fatherCtrl = TextEditingController();
      _phoneCtrl = TextEditingController(text: '+923');
      _bFormCtrl = TextEditingController();
      _fatherCnicCtrl = TextEditingController();
      _admissionDateCtrl = TextEditingController(text: todayStr);
      _dobCtrl = TextEditingController();
      _firstDoseCtrl = TextEditingController();
      _secondDoseCtrl = TextEditingController();
      _slcCtrl = TextEditingController();
      _gender = 'male';
      _status = 'active';
      _isVaccinated = false;
      _photoPath = null;
    }
  }

  @override
  void dispose() {
    _admissionCtrl.dispose();
    _rollCtrl.dispose();
    _nameCtrl.dispose();
    _fatherCtrl.dispose();
    _phoneCtrl.dispose();
    _bFormCtrl.dispose();
    _fatherCnicCtrl.dispose();
    _admissionDateCtrl.dispose();
    _dobCtrl.dispose();
    _firstDoseCtrl.dispose();
    _secondDoseCtrl.dispose();
    _slcCtrl.dispose();
    _struckOffReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() => _photoPath = picked.path);
      }
    } catch (e) {
      Get.snackbar(
        'Photo Selection',
        'Could not access image: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Student Profile Photo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF2563EB)),
                ),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF16A34A)),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              if (_photoPath != null)
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  title: const Text('Remove Photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFFDC2626))),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _photoPath = null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    final studentsCtrl = Get.find<StudentsController>();
    final attendanceCtrl = Get.find<AttendanceController>();

    final cls = attendanceCtrl.selectedClass.value;
    final sec = attendanceCtrl.selectedSection.value;
    if (cls == null || sec == null) {
      Get.snackbar(
        'Class Selection Required',
        'Please select a class and section before saving student profile.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.amber.shade900,
        colorText: Colors.white,
      );
      return;
    }

    if (isEditing) {
      final isAdmin = Get.isRegistered<AuthController>() &&
          (Get.find<AuthController>().currentUser.value?.isAdmin ?? false);
      if (!isAdmin) {
        Get.snackbar(
          'Head Teacher Approval Required',
          'Normal staff cannot directly edit existing student details. Please contact the Head Teacher to approve changes.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.warning,
          colorText: Colors.white,
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      if (isEditing) {
        final existing = widget.studentToEdit!;
        final success = await studentsCtrl.updateExistingStudent(
          existing: existing,
          classId: cls.id,
          sectionId: sec.id,
          admissionNumber: _admissionCtrl.text.trim(),
          rollNumber: _rollCtrl.text.trim().isEmpty ? null : _rollCtrl.text.trim(),
          fullName: _nameCtrl.text.trim(),
          fatherName: _fatherCtrl.text.trim(),
          gender: _gender,
          dateOfBirth: _dobCtrl.text.trim().isEmpty ? null : _dobCtrl.text.trim(),
          status: _status,
          parentPhone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
          studentCnic: _bFormCtrl.text.trim().isEmpty ? null : _bFormCtrl.text.trim(),
          studentBForm: _bFormCtrl.text.trim().isEmpty ? null : _bFormCtrl.text.trim(),
          fatherCnic: _fatherCnicCtrl.text.trim().isEmpty ? null : _fatherCnicCtrl.text.trim(),
          photoUrl: _photoPath,
          isVaccinated: _isVaccinated,
          vaccineFirstDoseDate: _firstDoseCtrl.text.trim().isEmpty ? null : _firstDoseCtrl.text.trim(),
          vaccineSecondDoseDate: _secondDoseCtrl.text.trim().isEmpty ? null : _secondDoseCtrl.text.trim(),
          leavingReason: _struckOffReasonCtrl.text.trim().isEmpty ? null : _struckOffReasonCtrl.text.trim(),
          slcNumber: _slcCtrl.text.trim().isEmpty ? null : _slcCtrl.text.trim(),
        );

        if (success) {
          // Broadcast school-wide transparency notification to all staff
          try {
            final adminName = Get.isRegistered<AuthController>()
                ? (Get.find<AuthController>().currentUser.value?.name ?? 'Head Teacher')
                : 'Head Teacher';
            final changes = <String>[];
            final newName = _nameCtrl.text.trim();
            final newFather = _fatherCtrl.text.trim();
            final newDob = _dobCtrl.text.trim();
            final newAdm = _admissionCtrl.text.trim();
            final newRoll = _rollCtrl.text.trim();
            if (newName != existing.fullName) changes.add('Name ($newName)');
            if (newFather != existing.fatherOrGuardianName) changes.add('Father Name');
            if (newDob.isNotEmpty && newDob != (existing.dateOfBirth ?? '')) changes.add('DOB ($newDob)');
            if (newAdm != existing.admissionNumber) changes.add('Adm #$newAdm');
            if (newRoll != (existing.rollNumber ?? '')) changes.add('Roll No');
            if (cls.id != existing.classId) changes.add('Class (${cls.name})');
            if (_status != existing.status) changes.add('Status ($_status)');
            final summary = changes.isEmpty ? 'Profile details updated' : changes.join(', ');

            NotificationService.instance.sendSchoolAlert(
              type: 'student_updated',
              title: '📝 Student Record Updated',
              bodyText: '$adminName updated ${existing.fullName} (Adm #$newAdm): $summary.',
              data: {
                'studentId': existing.id,
                'admissionNumber': newAdm,
              },
            );
          } catch (_) {}

          if (mounted) {
            Get.back();
          }
        }
      } else {
        final success = await studentsCtrl.registerStudent(
          admissionNumber: _admissionCtrl.text.trim(),
          rollNumber: _rollCtrl.text.trim().isEmpty ? null : _rollCtrl.text.trim(),
          fullName: _nameCtrl.text.trim(),
          fatherName: _fatherCtrl.text.trim(),
          gender: _gender,
          dateOfBirth: _dobCtrl.text.trim().isEmpty ? null : _dobCtrl.text.trim(),
          admissionDate: _admissionDateCtrl.text.trim(),
          parentPhone: _phoneCtrl.text.trim(),
          studentCnic: _bFormCtrl.text.trim().isEmpty ? null : _bFormCtrl.text.trim(),
          studentBForm: _bFormCtrl.text.trim().isEmpty ? null : _bFormCtrl.text.trim(),
          fatherCnic: _fatherCnicCtrl.text.trim().isEmpty ? null : _fatherCnicCtrl.text.trim(),
          photoUrl: _photoPath,
          isVaccinated: _isVaccinated,
          vaccineFirstDoseDate: _firstDoseCtrl.text.trim().isEmpty ? null : _firstDoseCtrl.text.trim(),
          vaccineSecondDoseDate: _secondDoseCtrl.text.trim().isEmpty ? null : _secondDoseCtrl.text.trim(),
        );

        if (success && mounted) {
          final newStudent = studentsCtrl.students.firstWhereOrNull(
            (s) => s.admissionNumber.toLowerCase() == _admissionCtrl.text.trim().toLowerCase(),
          );

          Get.back();

          if (newStudent != null) {
            Get.to(() => StudentIdCardView(
                  student: newStudent,
                  schoolName: 'Govt Primary School Gulbahar No. 1 Peshawar',
                  className: cls.name,
                  sectionName: sec.name,
                ));
          }
        }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final attendanceCtrl = Get.find<AttendanceController>();

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          isEditing ? 'Student Profile' : 'New Admission',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            border: Border(top: BorderSide(color: AppTheme.bentoBorder(context))),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(isEditing ? Icons.check_circle_rounded : Icons.qr_code_2_rounded, size: 19),
              label: Text(
                _isSubmitting
                    ? (isEditing ? 'Saving Changes...' : 'Registering Student...')
                    : (isEditing ? 'Save Student Profile' : 'Enroll & Generate QR ID Card'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              onPressed: _isSubmitting ? null : _submitForm,
            ),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 30),
          children: [
            // 1. Compact Student Identity & Class Header Card
            Obx(() {
              final cls = attendanceCtrl.selectedClass.value?.name ?? 'Select Class';
              final sec = attendanceCtrl.selectedSection.value?.name;
              final isStruckOff = _status == 'inactive';

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: _cardStyle(),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _showPhotoOptions,
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isStruckOff ? const Color(0xFFDC2626) : AppColors.primaryDark,
                                    width: 1.8,
                                  ),
                                ),
                                child: StudentAvatar(
                                  name: _nameCtrl.text.isNotEmpty ? _nameCtrl.text : 'Student',
                                  photoUrl: _photoPath,
                                  gender: _gender,
                                  radius: 30,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryDark,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                                child: const Icon(Icons.camera_alt_rounded, size: 11, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _nameCtrl.text.trim().isEmpty
                                          ? (isEditing ? 'Student Record' : 'New Student Admission')
                                          : _nameCtrl.text.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isStruckOff
                                          ? const Color(0xFFFEE2E2)
                                          : const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isStruckOff ? 'STRUCK OFF' : _status.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: isStruckOff
                                            ? const Color(0xFFB91C1C)
                                            : const Color(0xFF166534),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Roll #${_rollCtrl.text.isEmpty ? "-" : _rollCtrl.text} • Adm #${_admissionCtrl.text}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () => showClassPickerSheet(context, attendanceCtrl),
                                borderRadius: BorderRadius.circular(7),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF0FDF4),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(color: const Color(0xFFBBF7D0)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.school_rounded, size: 13, color: AppColors.primaryDark),
                                      const SizedBox(width: 5),
                                      Text(
                                        sec == null ? cls : '$cls • $sec',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      const Icon(Icons.unfold_more_rounded, size: 13, color: AppColors.primaryDark),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 16),

            // 2. Academic & Register Credentials
            _sectionLabel(
              icon: Icons.app_registration_rounded,
              color: const Color(0xFF2563EB),
              title: 'ACADEMIC & REGISTER CREDENTIALS',
              urdu: 'داخلہ و حاضری نمبر',
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardStyle(),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _fieldWrapper(
                          label: 'Admission Number *',
                          child: TextFormField(
                            controller: _admissionCtrl,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            decoration: _fieldDeco(hint: 'e.g. KPK-2026-001'),
                            onChanged: (_) => setState(() {}),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _fieldWrapper(
                          label: 'Roll No',
                          child: TextFormField(
                            controller: _rollCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            decoration: _fieldDeco(hint: 'e.g. 1'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  _fieldWrapper(
                    label: 'Date of Admission',
                    child: TextFormField(
                      controller: _admissionDateCtrl,
                      readOnly: true,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(DateTime.now().year - 10),
                          lastDate: DateTime.now(),
                          helpText: 'Select Admission Date',
                        );
                        if (picked != null) {
                          _admissionDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
                        }
                      },
                      decoration: _fieldDeco(
                        suffixIcon: const Icon(Icons.calendar_month_rounded, size: 18, color: Color(0xFF64748B)),
                      ),
                    ),
                  ),

                  // Safe Enrollment Status Pills (Active / Transferred / Graduated — Admin-only for SLC transitions)
                  if (isEditing && _status != 'inactive') ...[
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Academic Progression Status',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                            ),
                            if (!_canEditIdentity) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.lock_outline_rounded, size: 13, color: Color(0xFF94A3B8)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _statusPill('active', 'Active Enrolled', const Color(0xFF16A34A), enabled: _canEditIdentity),
                            _statusPill('transferred', 'Transferred (SLC)', const Color(0xFFD97706), enabled: _canEditIdentity),
                            _statusPill('graduated', 'Graduated (Class 5)', const Color(0xFF2563EB), enabled: _canEditIdentity),
                          ],
                        ),
                        if (!_canEditIdentity)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'Only the Head Teacher (Admin) can issue an SLC or change withdrawal status.',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                            ),
                          ),
                        if (_status == 'transferred' || _status == 'graduated') ...[
                          const SizedBox(height: 10),
                          _fieldWrapper(
                            label: 'School Leaving Certificate (SLC) No.',
                            child: TextFormField(
                              controller: _slcCtrl,
                              readOnly: !_canEditIdentity,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              decoration: _fieldDeco(hint: 'e.g. SLC-KPK-8842'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. Student Identity
            _sectionLabel(
              icon: Icons.person_rounded,
              color: const Color(0xFF0F5132),
              title: 'STUDENT IDENTITY',
              urdu: 'طالب علم کی معلومات',
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardStyle(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldWrapper(
                    label: _canEditIdentity ? 'Full Name *' : 'Full Name (Locked for Staff/Teacher)',
                    child: TextFormField(
                      controller: _nameCtrl,
                      enabled: _canEditIdentity,
                      readOnly: !_canEditIdentity,
                      textCapitalization: TextCapitalization.words,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _canEditIdentity ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                      decoration: _fieldDeco(hint: 'e.g. Ahmad Khan'),
                      onChanged: (_) => setState(() {}),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter student name' : null,
                    ),
                  ),
                  const SizedBox(height: 11),
                  _fieldWrapper(
                    label: _canEditIdentity ? 'Father / Guardian Name *' : 'Father / Guardian Name (Locked for Staff/Teacher)',
                    child: TextFormField(
                      controller: _fatherCtrl,
                      enabled: _canEditIdentity,
                      readOnly: !_canEditIdentity,
                      textCapitalization: TextCapitalization.words,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _canEditIdentity ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                      decoration: _fieldDeco(hint: 'e.g. Muhammad Tariq'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter father name' : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gender',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: _genderPill(
                              label: 'Male (Boy)',
                              icon: Icons.male_rounded,
                              isSelected: _gender == 'male',
                              color: const Color(0xFF2563EB),
                              onTap: () => setState(() => _gender = 'male'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _genderPill(
                              label: 'Female (Girl)',
                              icon: Icons.female_rounded,
                              isSelected: _gender == 'female',
                              color: const Color(0xFFE11D48),
                              onTap: () => setState(() => _gender = 'female'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Expanded(
                        child: _fieldWrapper(
                          label: 'Date of Birth (DOB)',
                          child: TextFormField(
                            controller: _dobCtrl,
                            readOnly: true,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            decoration: _fieldDeco(
                              hint: 'DD-MM-YYYY',
                              suffixIcon: const Icon(Icons.cake_rounded, size: 16, color: Color(0xFF64748B)),
                            ),
                            onTap: () async {
                              final existing = PdfGeneratorService.parseFlexibleDate(_dobCtrl.text);
                              final d = await showDatePicker(
                                context: context,
                                initialDate: existing ?? DateTime(DateTime.now().year - 6),
                                firstDate: DateTime(2005),
                                lastDate: DateTime.now(),
                              );
                              if (d != null) {
                                _dobCtrl.text = DateFormat('dd-MM-yyyy').format(d);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _fieldWrapper(
                          label: 'Form-B / Child CNIC',
                          child: TextFormField(
                            controller: _bFormCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            decoration: _fieldDeco(hint: '17301-XXXXXXX-X'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. Guardian & Parent Contact
            _sectionLabel(
              icon: Icons.phone_android_rounded,
              color: const Color(0xFF7C3AED),
              title: 'GUARDIAN & PARENT CONTACT',
              urdu: 'رابطہ برائے واٹس ایپ',
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardStyle(),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _fieldWrapper(
                          label: 'Guardian Mobile / WhatsApp *',
                          child: TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            decoration: _fieldDeco(
                              hint: '+923001234567',
                              suffixIcon: const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Color(0xFF16A34A)),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Mobile required';
                              if (v.trim().length < 10) return 'Invalid number';
                              return null;
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _fieldWrapper(
                          label: 'Father CNIC (Optional)',
                          child: TextFormField(
                            controller: _fatherCnicCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            decoration: _fieldDeco(hint: '17301-XXXXXXX-X'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 5. Health & Vaccination
            _sectionLabel(
              icon: Icons.health_and_safety_rounded,
              color: const Color(0xFF0284C7),
              title: 'HEALTH & VACCINATION',
              urdu: 'حفاظتی ٹیکہ جات',
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardStyle(),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Immunization / Vaccinated Status',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                          ),
                          Text(
                            'Has the student received routine immunization?',
                            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      Switch.adaptive(
                        value: _isVaccinated,
                        activeTrackColor: const Color(0xFF0284C7),
                        onChanged: (val) => setState(() => _isVaccinated = val),
                      ),
                    ],
                  ),
                  if (_isVaccinated) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _fieldWrapper(
                            label: 'First Dose Date',
                            child: TextFormField(
                              controller: _firstDoseCtrl,
                              readOnly: true,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              decoration: _fieldDeco(
                                hint: 'YYYY-MM-DD',
                                suffixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
                              ),
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(2010),
                                  lastDate: DateTime.now(),
                                );
                                if (d != null) {
                                  _firstDoseCtrl.text = DateFormat('yyyy-MM-dd').format(d);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _fieldWrapper(
                            label: 'Second Dose Date',
                            child: TextFormField(
                              controller: _secondDoseCtrl,
                              readOnly: true,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              decoration: _fieldDeco(
                                hint: 'YYYY-MM-DD',
                                suffixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
                              ),
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(2010),
                                  lastDate: DateTime.now(),
                                );
                                if (d != null) {
                                  _secondDoseCtrl.text = DateFormat('yyyy-MM-dd').format(d);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          ],
        ),
      ),
    );
  }

  Widget _statusPill(String statusKey, String label, Color color, {bool enabled = true}) {
    final isSelected = _status == statusKey;
    return Opacity(
      opacity: enabled || isSelected ? 1.0 : 0.48,
      child: InkWell(
        onTap: enabled ? () => setState(() => _status = statusKey) : null,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? color : color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 1.2),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _genderPill({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: isSelected ? color : const Color(0xFF64748B)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? color : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel({
    required IconData icon,
    required Color color,
    required String title,
    required String urdu,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondary,
            letterSpacing: 0.6,
          ),
        ),
        const Spacer(),
        Text(
          urdu,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  Widget _fieldWrapper({
    required String label,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }

  BoxDecoration _cardStyle() {
    return BoxDecoration(
      color: AppTheme.surface(context),
      borderRadius: BorderRadius.circular(22),
    );
  }

  InputDecoration _fieldDeco({
    String? hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffixIcon,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10.5),
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8), fontWeight: FontWeight.normal),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primaryDark, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
    );
  }
}
