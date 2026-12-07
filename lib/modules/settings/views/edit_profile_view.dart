import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/staff_avatar.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../data/repositories/student_repository.dart';
import '../../admin/admin_controller.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';

/// Unified Samsung One UI Faculty & Head Teacher Profile, Service Record, Class Assignment & Security View.
/// - Self-edit mode (`targetStaff == null`): staff member can edit their own photo, personal details, service record & password/PIN.
/// - Admin managing another staff member (`targetStaff != null`): photo & personal details (Name, CNIC, Phone, Email) are locked read-only;
///   Head Teacher manages Role, Designation, Teaching status, Form Master Class, and optional password reset.
class EditProfileView extends StatefulWidget {
  final User? targetStaff;
  final String? currentClassId;

  const EditProfileView({
    super.key,
    this.targetStaff,
    this.currentClassId,
  });

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _authCtrl = Get.find<AuthController>();
  final ImagePicker _picker = ImagePicker();

  bool get _isManagingOtherStaff =>
      widget.targetStaff != null &&
      widget.targetStaff!.id != _authCtrl.currentUser.value?.id;

  int _activeTab = 0; // 0: Profile, 1: Service, 2: Security

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _cnicController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;
  late TextEditingController _pinController;

  String? _selectedDesignation;
  String? _selectedAvatarUrl;
  String _selectedRole = 'teacher';
  bool _isTeaching = true;
  String? _selectedClassId;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _obscurePin = true;
  bool _isSaving = false;

  // Goshwara Service Particulars
  late TextEditingController _fatherNameCtrl;
  late TextEditingController _personalNoCtrl;
  late TextEditingController _dobCtrl;
  late TextEditingController _acadQualCtrl;
  late TextEditingController _profQualCtrl;
  late TextEditingController _apptDateCtrl;
  late TextEditingController _transferDateCtrl;
  late TextEditingController _bpsCtrl;
  late TextEditingController _bpsDateCtrl;
  late TextEditingController _basicPayCtrl;
  late TextEditingController _villageCtrl;
  late TextEditingController _unionCouncilCtrl;
  late TextEditingController _districtCtrl;
  String _employmentType = 'permanent';
  TeacherGoshwaraProfile? _initialGoshwaraProfile;
  bool _isLoadingGoshwara = true;

  final List<String> _designationOptions = [
    'PST',
    'SPST',
    'PSHT',
  ];

  String? _normalizeDesignation(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final upper = raw.trim().toUpperCase();
    if (upper == 'PSHT' || upper.contains('(PSHT)') || upper.contains('HEAD TEACHER')) return 'PSHT';
    if (upper == 'SPST' || upper.contains('(SPST)') || upper.contains('SENIOR PRIMARY')) return 'SPST';
    if (upper == 'PST' || upper.contains('(PST)') || upper.contains('PRIMARY SCHOOL TEACHER')) return 'PST';
    return null;
  }

  static const List<String> _avatarPresets = [
    'preset_male_1',
    'preset_male_2',
    'preset_female_1',
    'preset_female_2',
    'preset_senior_1',
    'preset_scholar_1',
  ];

  @override
  void initState() {
    super.initState();
    final staff = widget.targetStaff;
    final current = _authCtrl.currentUser.value;
    _nameController = TextEditingController(text: staff?.name ?? current?.name ?? '');
    _emailController = TextEditingController(text: staff?.email ?? current?.email ?? '');
    _phoneController = TextEditingController(text: staff?.phone ?? current?.phone ?? '');
    _cnicController = TextEditingController(text: staff?.cnic ?? current?.cnic ?? '');
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
    _pinController = TextEditingController();

    _fatherNameCtrl = TextEditingController();
    _personalNoCtrl = TextEditingController();
    _dobCtrl = TextEditingController();
    _acadQualCtrl = TextEditingController();
    _profQualCtrl = TextEditingController();
    _apptDateCtrl = TextEditingController();
    _transferDateCtrl = TextEditingController();
    _bpsCtrl = TextEditingController(text: '14');
    _bpsDateCtrl = TextEditingController();
    _basicPayCtrl = TextEditingController();
    _villageCtrl = TextEditingController();
    _unionCouncilCtrl = TextEditingController();
    _districtCtrl = TextEditingController();

    _selectedDesignation = _normalizeDesignation(staff?.designation ?? current?.designation);
    _selectedAvatarUrl = staff?.avatarUrl ?? current?.avatarUrl;
    final rawRole = (staff?.role ?? current?.role ?? 'teacher').toLowerCase();
    _selectedRole = rawRole == 'admin' ? 'admin' : 'teacher';
    _selectedClassId = widget.currentClassId;

    _loadGoshwaraParticulars();
  }

  Future<void> _loadGoshwaraParticulars() async {
    final targetId = widget.targetStaff?.id ?? _authCtrl.currentUser.value?.id;
    if (targetId == null) {
      setState(() => _isLoadingGoshwara = false);
      return;
    }
    try {
      final studentRepo = Get.find<StudentRepository>();
      final prof = await studentRepo.getTeacherGoshwaraProfile(targetId);
      _initialGoshwaraProfile = prof;
      if (mounted) {
        setState(() {
          _isTeaching = prof.isTeaching;
          if (!_isTeaching) _selectedClassId = null;
          _fatherNameCtrl.text = prof.fatherName;
          _personalNoCtrl.text = prof.personalNo;
          _dobCtrl.text = prof.dob;
          _acadQualCtrl.text = prof.academicQualification;
          _profQualCtrl.text = prof.professionalQualification;
          _apptDateCtrl.text = prof.appointmentDate;
          _transferDateCtrl.text = prof.transferInDate;
          _bpsCtrl.text = prof.currentBps.isNotEmpty ? prof.currentBps : '14';
          _bpsDateCtrl.text = prof.bpsAwardDate;
          _basicPayCtrl.text = prof.basicPay > 0 ? prof.basicPay.toStringAsFixed(0) : '';
          _villageCtrl.text = prof.village;
          _unionCouncilCtrl.text = prof.unionCouncil;
          _districtCtrl.text = prof.district;
          _employmentType = prof.employmentType;
          _isLoadingGoshwara = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingGoshwara = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cnicController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _pinController.dispose();
    _fatherNameCtrl.dispose();
    _personalNoCtrl.dispose();
    _dobCtrl.dispose();
    _acadQualCtrl.dispose();
    _profQualCtrl.dispose();
    _apptDateCtrl.dispose();
    _transferDateCtrl.dispose();
    _bpsCtrl.dispose();
    _bpsDateCtrl.dispose();
    _basicPayCtrl.dispose();
    _villageCtrl.dispose();
    _unionCouncilCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() => _selectedAvatarUrl = picked.path);
      }
    } catch (e) {
      Get.snackbar('Photo Picker', 'Could not access photo: $e');
    }
  }

  Future<void> _pickDateInto(TextEditingController ctrl, {DateTime? initial, DateTime? first}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime(now.year - 25),
      firstDate: first ?? DateTime(1955),
      lastDate: now,
    );
    if (picked != null) {
      ctrl.text = DateFormat('dd-MM-yyyy').format(picked);
    }
  }

  void _showAvatarPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile Photo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _photoActionBtn(
                        icon: Icons.camera_alt_rounded,
                        label: 'Camera',
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickImage(ImageSource.camera);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _photoActionBtn(
                        icon: Icons.photo_library_rounded,
                        label: 'Gallery',
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickImage(ImageSource.gallery);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Or choose a preset badge',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.muted(context)),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _avatarPresets.map((preset) {
                      final isSelected = _selectedAvatarUrl == preset;
                      return GestureDetector(
                        onTap: () {
                          setState(() => _selectedAvatarUrl = preset);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? AppTheme.brand(context) : Colors.transparent,
                              width: 2.2,
                            ),
                          ),
                          child: _buildPresetAvatar(preset, size: 46),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (_selectedAvatarUrl != null && _selectedAvatarUrl!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: AppColors.absent),
                      onPressed: () {
                        setState(() => _selectedAvatarUrl = null);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Remove Photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _photoActionBtn({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.iconTileBg(context),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppTheme.bentoBorder(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppTheme.brand(context)),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.headline(context))),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetAvatar(String preset, {double size = 54}) {
    Color bg;
    IconData icon;
    switch (preset) {
      case 'preset_female_1':
      case 'preset_female_2':
        bg = const Color(0xFFFCE7F3);
        icon = Icons.face_3_rounded;
        break;
      case 'preset_senior_1':
        bg = const Color(0xFFFEF3C7);
        icon = Icons.account_circle_rounded;
        break;
      case 'preset_scholar_1':
        bg = const Color(0xFFE0E7FF);
        icon = Icons.school_rounded;
        break;
      default:
        bg = const Color(0xFFDCFCE7);
        icon = Icons.face_rounded;
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.56, color: AppColors.primaryDark),
    );
  }

  Future<void> _handleSave() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _activeTab = 0);
      Get.snackbar('Required Field', 'Full name is required.', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) return;

    final user = _authCtrl.currentUser.value;
    if (user == null) return;

    final newPassword = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();
    if (newPassword.isNotEmpty && newPassword != confirmPassword) {
      setState(() => _activeTab = 2);
      Get.snackbar(
        'Password Mismatch',
        'New password and confirmation do not match.',
        backgroundColor: const Color(0xFFFEE2E2),
        colorText: const Color(0xFF991B1B),
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final newPin = _pinController.text.trim();
    if (newPin.isNotEmpty && (newPin.length != 4 || int.tryParse(newPin) == null)) {
      setState(() => _activeTab = 2);
      Get.snackbar(
        'Invalid PIN',
        'PIN must be exactly 4 numeric digits.',
        backgroundColor: const Color(0xFFFEE2E2),
        colorText: const Color(0xFF991B1B),
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    setState(() => _isSaving = true);
    bool ok = true;
    final targetId = widget.targetStaff?.id ?? user.id;

    if (_isManagingOtherStaff) {
      try {
        await Get.find<AdminController>().updateTeacherProfile(
          teacherId: targetId,
          designation: _selectedDesignation,
          role: _selectedRole,
          password: newPassword.isEmpty ? null : newPassword,
          pinCode: newPin.isEmpty ? null : newPin,
          isTeaching: _isTeaching,
          assignedClassId: _isTeaching ? (_selectedClassId ?? '') : '',
        );
      } catch (e) {
        ok = false;
        Get.snackbar('Update Failed', e.toString().replaceAll('Exception: ', ''), snackPosition: SnackPosition.BOTTOM);
      }
    } else {
      ok = await _authCtrl.updateUserProfileAndCredentials(
        userId: user.id,
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        cnic: _cnicController.text.trim(),
        designation: _selectedDesignation,
        avatarUrl: _selectedAvatarUrl,
        newPassword: newPassword.isEmpty ? null : newPassword,
        newPin: newPin.isEmpty ? null : newPin,
      );
    }

    try {
      final currentProf = _initialGoshwaraProfile ?? TeacherGoshwaraProfile(userId: targetId);
      final updatedProf = currentProf.copyWith(
        isTeaching: _isManagingOtherStaff ? _isTeaching : currentProf.isTeaching,
        fatherName: _fatherNameCtrl.text.trim(),
        personalNo: _personalNoCtrl.text.trim(),
        dob: _dobCtrl.text.trim(),
        academicQualification: _acadQualCtrl.text.trim(),
        professionalQualification: _profQualCtrl.text.trim(),
        appointmentDate: _apptDateCtrl.text.trim(),
        transferInDate: _transferDateCtrl.text.trim(),
        currentBps: _bpsCtrl.text.trim(),
        bpsAwardDate: _bpsDateCtrl.text.trim(),
        basicPay: double.tryParse(_basicPayCtrl.text.trim()) ?? 0.0,
        village: _villageCtrl.text.trim(),
        unionCouncil: _unionCouncilCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        employmentType: _employmentType,
      );
      final studentRepo = Get.find<StudentRepository>();
      await studentRepo.saveTeacherGoshwaraProfile(updatedProf);
    } catch (_) {}

    setState(() => _isSaving = false);

    if (ok && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authCtrl.currentUser.value;
    final isAdmin = user?.isAdmin ?? false;
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final cardBg = AppTheme.surface(context);
    final canvasBg = AppTheme.canvas(context);
    final borderColor = AppTheme.bentoBorder(context);
    final brandColor = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        title: Text(
          _isManagingOtherStaff ? 'Manage Staff Profile' : 'Edit Profile',
          style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.35, color: textPrimary),
        ),
        backgroundColor: canvasBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          color: canvasBg,
          child: SizedBox(
            height: 52,
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryCtaBg(context),
                foregroundColor: AppTheme.primaryCtaFg(context),
                shape: const StadiumBorder(),
              ),
              onPressed: _isSaving ? null : _handleSave,
              icon: _isSaving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryCtaFg(context)),
                    )
                  : const Icon(Icons.check_rounded, size: 20),
              label: Text(
                _isSaving ? 'Saving...' : 'Save Changes',
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // Samsung One UI Identity Card + Segmented Control
            Container(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _isManagingOtherStaff ? null : _showAvatarPicker,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            StaffAvatar(
                              name: _nameController.text.trim().isEmpty
                                  ? 'Staff'
                                  : _nameController.text.trim(),
                              avatarUrl: _selectedAvatarUrl,
                              size: 56,
                              borderRadius: 28,
                            ),
                            if (!_isManagingOtherStaff)
                              Container(
                                padding: const EdgeInsets.all(4.5),
                                decoration: BoxDecoration(
                                  color: brandColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: cardBg, width: 1.8),
                                ),
                                child: const Icon(Icons.camera_alt_rounded, size: 11, color: Colors.white),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _nameController.text.trim().isEmpty
                                        ? 'Staff Member'
                                        : _nameController.text.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isAdmin
                                        ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.4) : const Color(0xFFFEF3C7))
                                        : (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.4) : const Color(0xFFDCFCE7)),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    isAdmin ? 'ADMIN' : 'FACULTY',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: isAdmin
                                          ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                                          : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _selectedDesignation ?? 'Faculty Member',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _showAvatarPicker,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Photo',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: brandColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 3-Segment Compact Switcher
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppTheme.iconTileBg(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        _segmentTab(0, 'Profile', Icons.person_outline_rounded),
                        _segmentTab(1, 'Service', Icons.badge_outlined),
                        _segmentTab(2, 'Security', Icons.lock_outline_rounded),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderColor),

            // Active Tab Content (Single-column, zero-overflow on all screen sizes)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: _activeTab == 0
                    ? _buildProfileTab()
                    : _activeTab == 1
                        ? _buildServiceTab()
                        : _buildSecurityTab(user),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentTab(int index, String label, IconData icon) {
    final selected = _activeTab == index;
    final cardBg = AppTheme.surface(context);
    final brandColor = AppTheme.brand(context);
    final textSecondary = AppTheme.muted(context);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? brandColor : textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? brandColor : textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileTab() {
    final locked = _isManagingOtherStaff;
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final canvas = AppTheme.canvas(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (locked) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardBox(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Role & Class Assignment',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: headline),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: canvas,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SwitchListTile.adaptive(
                    dense: true,
                    title: Text(
                      _isTeaching ? 'Teaching Staff' : 'Non-Teaching Staff',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: headline),
                    ),
                    subtitle: Text(
                      _isTeaching
                          ? 'Can be assigned as Form Master to a class'
                          : 'Class assignment disabled for non-teaching staff',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                    value: _isTeaching,
                    onChanged: (val) {
                      setState(() {
                        _isTeaching = val;
                        if (!val) _selectedClassId = null;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _fieldLabel('Account Role', context),
                DropdownButtonFormField<String>(
                  initialValue: _selectedRole,
                  isExpanded: true,
                  dropdownColor: AppTheme.surface(context),
                  decoration: _inputDecoration(context, hintText: 'Select role'),
                  items: const [
                    DropdownMenuItem(value: 'teacher', child: Text('Staff / Teacher')),
                    DropdownMenuItem(value: 'admin', child: Text('Head Teacher / Admin')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRole = val);
                  },
                ),
                if (_isTeaching) ...[
                  const SizedBox(height: 12),
                  _fieldLabel('Assign Form Master Class', context),
                  Builder(
                    builder: (_) {
                      final attCtrl = Get.find<AttendanceController>();
                      return DropdownButtonFormField<String?>(
                        key: ValueKey('ep_cls_${_selectedClassId ?? 'none'}'),
                        initialValue: attCtrl.classesList.any((c) => c.id == _selectedClassId)
                            ? _selectedClassId
                            : null,
                        isExpanded: true,
                        dropdownColor: AppTheme.surface(context),
                        decoration: _inputDecoration(context, hintText: 'Select class'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('No Class Assigned')),
                          ...attCtrl.classesList.map(
                            (c) => DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                          ),
                        ],
                        onChanged: (val) => setState(() => _selectedClassId = val),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardBox(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (locked) ...[
                Row(
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 15, color: muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Personal details & photo can only be edited by the staff member.',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              _fieldLabel('Full Name *', context),
              TextFormField(
                controller: _nameController,
                readOnly: locked,
                enabled: !locked,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: locked ? muted : headline),
                decoration: _inputDecoration(context, hintText: 'e.g. Muhammad Farman'),
                validator: (val) => (val == null || val.trim().isEmpty) ? 'Full name is required' : null,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Designation / Cadre', context),
              DropdownButtonFormField<String>(
                initialValue: _selectedDesignation,
                isExpanded: true,
                dropdownColor: AppTheme.surface(context),
                decoration: _inputDecoration(context, hintText: 'Select designation'),
                items: _designationOptions.map((role) {
                  return DropdownMenuItem(
                    value: role,
                    child: Text(
                      role,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: headline),
                    ),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedDesignation = val),
              ),
              const SizedBox(height: 12),
              _fieldLabel('CNIC Number', context),
              TextFormField(
                controller: _cnicController,
                readOnly: locked,
                enabled: !locked,
                keyboardType: TextInputType.number,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: locked ? muted : headline),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9\-]')),
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: _inputDecoration(context, hintText: '17301-XXXXXXX-X'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Mobile / WhatsApp', context),
              TextFormField(
                controller: _phoneController,
                readOnly: locked,
                enabled: !locked,
                keyboardType: TextInputType.phone,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: locked ? muted : headline),
                decoration: _inputDecoration(context, hintText: '03XX-XXXXXXX'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Email Address', context),
              TextFormField(
                controller: _emailController,
                readOnly: locked,
                enabled: !locked,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: locked ? muted : headline),
                decoration: _inputDecoration(context, hintText: 'teacher@kpese.gov.pk'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServiceTab() {
    if (_isLoadingGoshwara) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel("Father's Name", context),
          TextFormField(
            controller: _fatherNameCtrl,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(context, hintText: 'Father name'),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Personal Number', context),
          TextFormField(
            controller: _personalNoCtrl,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(context, hintText: 'e.g. 10293847'),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Date of Birth', context),
          TextFormField(
            controller: _dobCtrl,
            readOnly: true,
            onTap: () => _pickDateInto(_dobCtrl, initial: DateTime(1990, 1, 1)),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'DD-MM-YYYY',
              suffixIcon: Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.muted(context)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('BPS Scale', context),
                    TextFormField(
                      controller: _bpsCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
                      decoration: _inputDecoration(context, hintText: '14'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('Basic Pay (PKR)', context),
                    TextFormField(
                      controller: _basicPayCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
                      decoration: _inputDecoration(context, hintText: 'e.g. 45000'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _fieldLabel('BPS Award Date', context),
          TextFormField(
            controller: _bpsDateCtrl,
            readOnly: true,
            onTap: () => _pickDateInto(_bpsDateCtrl, initial: DateTime(2022, 1, 1)),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'DD-MM-YYYY',
              suffixIcon: Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.muted(context)),
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Academic Qualification', context),
          TextFormField(
            controller: _acadQualCtrl,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(context, hintText: 'e.g. MA / BS'),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Professional Qualification', context),
          TextFormField(
            controller: _profQualCtrl,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(context, hintText: 'e.g. B.Ed / M.Ed'),
          ),
          const SizedBox(height: 12),
          _fieldLabel('First Appointment Date', context),
          TextFormField(
            controller: _apptDateCtrl,
            readOnly: true,
            onTap: () => _pickDateInto(_apptDateCtrl, initial: DateTime(2018, 1, 1)),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'DD-MM-YYYY',
              suffixIcon: Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.muted(context)),
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('School Joining Date', context),
          TextFormField(
            controller: _transferDateCtrl,
            readOnly: true,
            onTap: () => _pickDateInto(_transferDateCtrl, initial: DateTime(2021, 1, 1)),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'DD-MM-YYYY',
              suffixIcon: Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.muted(context)),
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Domicile / Village', context),
          TextFormField(
            controller: _villageCtrl,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(context, hintText: 'Village or city'),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Employment Nature', context),
          DropdownButtonFormField<String>(
            initialValue: _employmentType,
            isExpanded: true,
            dropdownColor: AppTheme.surface(context),
            decoration: _inputDecoration(context),
            items: [
              DropdownMenuItem(value: 'permanent', child: Text('Permanent', style: TextStyle(fontSize: 13, color: AppTheme.headline(context)))),
              DropdownMenuItem(value: 'fixed', child: Text('Contract / Fixed', style: TextStyle(fontSize: 13, color: AppTheme.headline(context)))),
            ],
            onChanged: (v) => setState(() => _employmentType = v ?? 'permanent'),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityTab(dynamic user) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel('New Password (Optional)', context),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'Leave blank to keep current',
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Confirm New Password', context),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppTheme.headline(context)),
            decoration: _inputDecoration(
              context,
              hintText: 'Re-enter new password',
              suffixIcon: IconButton(
                icon: Icon(_obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('4-Digit Offline PIN', context),
          TextFormField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: _obscurePin,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 4, color: AppTheme.headline(context)),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _inputDecoration(
              context,
              hintText: 'Leave blank to keep existing PIN',
              suffixIcon: IconButton(
                icon: Icon(_obscurePin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _obscurePin = !_obscurePin),
              ),
            ),
          ),
          Divider(height: 24, color: AppTheme.bentoBorder(context)),
          FutureBuilder<bool>(
            future: BiometricAuthService.isBiometricsSupported(),
            builder: (context, snapshot) {
              final isHardwareSupported = snapshot.data ?? false;
              if (!isHardwareSupported) {
                return Row(
                  children: [
                    Icon(Icons.fingerprint_rounded, size: 18, color: AppTheme.muted(context)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Biometric unlock is not available on this device.',
                        style: TextStyle(fontSize: 12, color: AppTheme.muted(context)),
                      ),
                    ),
                  ],
                );
              }

              return Obx(() {
                final isEnabled = _authCtrl.isBiometricEnabled.value;
                return SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  secondary: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.iconTileBg(context),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: AppTheme.bentoBorder(context)),
                    ),
                    child: Icon(Icons.fingerprint_rounded, color: AppTheme.brand(context), size: 20),
                  ),
                  title: Text(
                    'Biometric Quick Unlock',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.headline(context)),
                  ),
                  subtitle: Text(
                    isEnabled ? 'Enabled for 1-tap offline sign-in' : 'Use fingerprint or face unlock',
                    style: TextStyle(fontSize: 11, color: AppTheme.muted(context)),
                  ),
                  value: isEnabled,
                  activeTrackColor: AppTheme.brand(context),
                  onChanged: (val) async {
                    if (val) {
                      final ok = await BiometricAuthService.authenticate(
                        reason: 'Confirm biometrics to enable instant unlock',
                      );
                      if (ok) {
                        await BiometricAuthService.setBiometricEnabled(
                          true,
                          userId: user?.id,
                          name: _nameController.text.trim(),
                          role: user?.role,
                        );
                        await _authCtrl.checkBiometricStatus();
                      }
                    } else {
                      await BiometricAuthService.setBiometricEnabled(false);
                      await _authCtrl.checkBiometricStatus();
                    }
                  },
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5, left: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.muted(context),
        ),
      ),
    );
  }

  BoxDecoration _cardBox(BuildContext context) {
    return BoxDecoration(
      color: AppTheme.surface(context),
      borderRadius: BorderRadius.circular(24),
    );
  }

  InputDecoration _inputDecoration(
    BuildContext context, {
    String? hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      counterText: '',
      isDense: true,
      suffixIcon: suffixIcon,
      hintStyle: TextStyle(fontSize: 12.5, color: AppTheme.muted(context)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppTheme.brand(context), width: 1.4),
      ),
      filled: true,
      fillColor: AppTheme.canvas(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }
}
