import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../attendance/attendance_controller.dart';
import '../admin_controller.dart';

/// Dedicated, professional teacher registration view with optional profile picture,
/// full employment details, Form Master class assignment, and offline PIN setup.
class RegisterTeacherView extends StatefulWidget {
  const RegisterTeacherView({super.key});

  @override
  State<RegisterTeacherView> createState() => _RegisterTeacherViewState();
}

class _RegisterTeacherViewState extends State<RegisterTeacherView> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _cnicCtrl = TextEditingController();
  final TextEditingController _pinCtrl = TextEditingController(text: '1234');
  final TextEditingController _passwordCtrl = TextEditingController(text: 'Teacher@123');

  String _designation = 'Primary School Teacher (PST)';
  String _role = 'teacher'; // 'teacher' | 'admin'
  String _authMode = 'email'; // 'email' | 'cnic'
  String? _selectedClassId;
  String? _avatarPath; // Local file path or preset avatar id
  bool _isSaving = false;
  bool _hasSubmitted = false;

  /// Generates a strong, readable 8-character password (e.g. KM@482nx):
  /// 2 uppercase + 1 symbol + 3 digits + 2 lowercase (excludes ambiguous 0/O, 1/l/I).
  String _generateStaffPassword() {
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const lower = 'abcdefghjkmnpqrstuvwxyz';
    const digits = '23456789';
    const symbols = '@#\$!';
    final rng = Random.secure();
    String pick(String chars, int count) =>
        List.generate(count, (_) => chars[rng.nextInt(chars.length)]).join();
    return '${pick(upper, 2)}${pick(symbols, 1)}${pick(digits, 3)}${pick(lower, 2)}';
  }

  final ImagePicker _picker = ImagePicker();

  static const List<String> _designationOptions = [
    'Primary School Teacher (PST)',
    'Senior Primary School Teacher (SPST)',
    'Head Teacher / Incharge (PSHT)',
    'Certified Teacher (CT)',
    'Arabic Teacher (AT)',
    'Theology Teacher (TT)',
    'Physical Education Teacher (PET)',
    'Drawing Master (DM)',
    'Qari / Arabic Teacher',
    'Class IV / Naib Qasid (نائب قاصد)',
    'Chowkidar (چوکیدار)',
    'Mali / Ground Staff (مالی)',
    'Water Carrier / Sweeper (خاک روب)',
    'School Administrator / Clerk',
    'IT Incharge / Lab Assistant',
  ];

  static const List<String> _avatarPresets = [
    'preset_male_1',
    'preset_male_2',
    'preset_female_1',
    'preset_female_2',
    'preset_senior_1',
    'preset_scholar_1',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _cnicCtrl.dispose();
    _pinCtrl.dispose();
    _passwordCtrl.dispose();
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
      if (picked != null) {
        setState(() {
          _avatarPath = picked.path;
        });
      }
    } catch (e) {
      Get.snackbar('Image Picker', 'Could not open camera or gallery: $e');
    }
  }

  void _showAvatarOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose Profile Picture',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _photoOptionButton(
                      icon: Icons.camera_alt_rounded,
                      label: 'Take Photo',
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickImage(ImageSource.camera);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _photoOptionButton(
                      icon: Icons.photo_library_rounded,
                      label: 'Choose Gallery',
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
                'Or Select Professional Avatar Preset',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.muted(context)),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _avatarPresets.map((preset) {
                    final isSel = _avatarPath == preset;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _avatarPath = preset);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSel ? AppTheme.brand(context) : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: _buildPresetAvatar(preset, size: 52),
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (_avatarPath != null) ...[
                const SizedBox(height: 14),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AppColors.absent),
                    onPressed: () {
                      setState(() => _avatarPath = null);
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove Photo', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoOptionButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.iconTileBg(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.bentoBorder(context)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 26, color: AppTheme.brand(context)),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.headline(context))),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetAvatar(String preset, {double size = 80}) {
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
      child: Icon(icon, size: size * 0.58, color: AppColors.primaryDark),
    );
  }

  Widget _buildAvatarPreview() {
    final brandColor = AppTheme.brand(context);
    final cardBg = AppTheme.surface(context);

    return Center(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cardBg,
              border: Border.all(color: brandColor, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: _avatarPath == null
                  ? Container(
                      color: AppTheme.brandSoftBg(context),
                      child: Icon(Icons.person_add_rounded, size: 50, color: brandColor),
                    )
                  : _avatarPath!.startsWith('preset_')
                      ? _buildPresetAvatar(_avatarPath!, size: 100)
                      : Image.file(
                          File(_avatarPath!),
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => _buildPresetAvatar('preset_male_1', size: 100),
                        ),
            ),
          ),
          InkWell(
            onTap: _showAvatarOptionsSheet,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: brandColor,
                shape: BoxShape.circle,
                border: Border.all(color: cardBg, width: 2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 6),
                ],
              ),
              child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSaving || _hasSubmitted) return;
    if (!_formKey.currentState!.validate()) return;

    final adminCtrl = Get.find<AdminController>();
    final isCnicMode = _authMode == 'cnic';
    final trimmedEmail = isCnicMode ? '' : _emailCtrl.text.trim().toLowerCase();
    final trimmedCnic = _cnicCtrl.text.trim();
    final cnicDigits = trimmedCnic.replaceAll(RegExp(r'[^0-9]'), '');

    // Prevent registering the same staff member twice by email or CNIC
    if (trimmedEmail.isNotEmpty &&
        adminCtrl.teachers.any((t) => (t.email ?? '').trim().toLowerCase() == trimmedEmail)) {
      Get.snackbar(
        'Already Registered',
        'A staff member with email "$trimmedEmail" is already registered.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (cnicDigits.isNotEmpty &&
        adminCtrl.teachers.any((t) => (t.cnic ?? '').replaceAll(RegExp(r'[^0-9]'), '') == cnicDigits)) {
      Get.snackbar(
        'Already Registered',
        'A staff member with CNIC "$trimmedCnic" is already registered.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final finalPassword = isCnicMode
        ? (_passwordCtrl.text.trim().isNotEmpty ? _passwordCtrl.text.trim() : _generateStaffPassword())
        : (_passwordCtrl.text.trim().isNotEmpty ? _passwordCtrl.text.trim() : 'Teacher@123');

    setState(() => _isSaving = true);
    try {
      final staffName = _nameCtrl.text.trim();
      await adminCtrl.addTeacher(
        name: staffName,
        email: trimmedEmail,
        phone: _phoneCtrl.text.trim(),
        role: _role,
        pinCode: _pinCtrl.text.trim().isEmpty ? '1234' : _pinCtrl.text.trim(),
        password: finalPassword,
        avatarUrl: _avatarPath,
        cnic: trimmedCnic,
        designation: _designation,
        assignedClassId: _selectedClassId,
      );

      _hasSubmitted = true;
      if (!mounted) return;
      if (isCnicMode) {
        await _showCnicCredentialsDialog(
          staffName: staffName,
          cnic: trimmedCnic,
          password: finalPassword,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _isSaving = false);
      Get.snackbar(
        'Registration Error',
        e.toString().replaceAll('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _showCnicCredentialsDialog({
    required String staffName,
    required String cnic,
    required String password,
  }) async {
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: canvas,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.verified_user_rounded, color: brand, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Staff Login Credentials',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: headline),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share these login details with $staffName to sign in with CNIC:',
              style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: bentoBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('CNIC (Login ID)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: muted)),
                  const SizedBox(height: 2),
                  Text(cnic, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: headline)),
                  Divider(height: 16, color: bentoBorder),
                  Text('Password (8 chars)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: muted)),
                  const SizedBox(height: 2),
                  Text(
                    password,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: brand),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'Login CNIC: $cnic\nPassword: $password'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Credentials copied to clipboard')),
              );
            },
            icon: Icon(Icons.copy_rounded, size: 16, color: brand),
            label: Text('Copy', style: TextStyle(color: brand, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryCtaBg(context),
              foregroundColor: AppTheme.primaryCtaFg(context),
              shape: const StadiumBorder(),
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attCtrl = Get.find<AttendanceController>();
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final cardBg = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final brandColor = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text('Register Staff Member', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: textPrimary)),
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar Picker Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    _buildAvatarPreview(),
                    const SizedBox(height: 10),
                    Text(
                      _avatarPath != null ? 'Profile Picture Selected' : 'Add Optional Profile Picture',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap to upload or choose an avatar',
                      style: TextStyle(fontSize: 11, color: textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: brandColor,
                        side: BorderSide(color: brandColor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _showAvatarOptionsSheet,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 15),
                      label: Text(_avatarPath != null ? 'Change Photo' : 'Select Photo', style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Employment Details Card
              _sectionCard(
                title: 'Staff Information',
                icon: Icons.person_outline_rounded,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      hintText: 'Enter full name',
                      prefixIcon: Icon(Icons.badge_outlined, size: 20),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter staff name' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _designation,
                    isExpanded: true,
                    dropdownColor: cardBg,
                    decoration: const InputDecoration(
                      labelText: 'Designation',
                      prefixIcon: Icon(Icons.work_outline_rounded, size: 20),
                    ),
                    items: _designationOptions
                        .map((d) => DropdownMenuItem(
                              value: d,
                              child: Text(
                                d,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: textPrimary),
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _designation = val;
                          if (val.contains('Head Teacher')) {
                            _role = 'admin';
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  // Role Selector
                  Text('Access Role', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _roleOption(
                          roleKey: 'teacher',
                          label: 'Teacher',
                          desc: 'Assigned class attendance',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _roleOption(
                          roleKey: 'admin',
                          label: 'Head / Admin',
                          desc: 'Full school management',
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Contact & Identification Card
              _sectionCard(
                title: 'Login ID & Contact',
                icon: Icons.contact_phone_outlined,
                children: [
                  Text('Register Account With *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _authModeOption(
                          modeKey: 'email',
                          icon: Icons.email_outlined,
                          label: 'Email',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _authModeOption(
                          modeKey: 'cnic',
                          icon: Icons.credit_card_outlined,
                          label: 'CNIC',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_authMode == 'email') ...[
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address *',
                        hintText: 'name@school.com',
                        prefixIcon: Icon(Icons.email_outlined, size: 20),
                      ),
                      validator: (v) {
                        final val = v?.trim() ?? '';
                        if (val.isEmpty || !val.contains('@') || !val.contains('.')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _cnicCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'CNIC (Optional)',
                        hintText: 'XXXXX-XXXXXXX-X',
                        prefixIcon: Icon(Icons.credit_card_outlined, size: 20),
                      ),
                    ),
                  ] else ...[
                    TextFormField(
                      controller: _cnicCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'CNIC Number *',
                        hintText: 'XXXXX-XXXXXXX-X',
                        prefixIcon: Icon(Icons.credit_card_outlined, size: 20),
                      ),
                      validator: (v) {
                        final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                        if (digits.length != 13) {
                          return 'Enter a 13-digit CNIC';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: '03XX-XXXXXXX',
                      prefixIcon: Icon(Icons.phone_outlined, size: 20),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Form Master Class Assignment Card
              _sectionCard(
                title: 'Class Assignment',
                icon: Icons.meeting_room_outlined,
                children: [
                  Obx(() {
                    final classes = attCtrl.classesList;
                    return DropdownButtonFormField<String?>(
                      initialValue: _selectedClassId,
                      isExpanded: true,
                      dropdownColor: cardBg,
                      decoration: const InputDecoration(
                        labelText: 'Assigned Class',
                        prefixIcon: Icon(Icons.class_outlined, size: 20),
                      ),
                      hint: Text('Unassigned', style: TextStyle(fontSize: 13, color: textSecondary)),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Unassigned',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: textPrimary),
                          ),
                        ),
                        ...classes.map((c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(
                                '${c.name} (${attCtrl.classEnrollmentMap[c.id] ?? 0})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: textPrimary),
                              ),
                            )),
                      ],
                      onChanged: (val) => setState(() => _selectedClassId = val),
                    );
                  }),
                ],
              ),

              const SizedBox(height: 16),

              // Security & PIN Card
              _sectionCard(
                title: 'Login Credentials',
                icon: Icons.lock_outline_rounded,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _pinCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          decoration: const InputDecoration(
                            labelText: 'Offline PIN *',
                            hintText: '4 digits',
                            counterText: '',
                            prefixIcon: Icon(Icons.pin, size: 20),
                          ),
                          validator: (v) => (v == null || v.trim().length != 4) ? '4 digits' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _authMode == 'email',
                          maxLength: _authMode == 'cnic' ? 8 : null,
                          decoration: InputDecoration(
                            labelText: _authMode == 'cnic' ? 'CNIC Password *' : 'Password',
                            hintText: _authMode == 'cnic' ? '8-char password' : 'Password',
                            counterText: '',
                            prefixIcon: const Icon(Icons.password_rounded, size: 20),
                            suffixIcon: _authMode == 'cnic'
                                ? IconButton(
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    tooltip: 'Generate new password',
                                    onPressed: () {
                                      setState(() {
                                        _passwordCtrl.text = _generateStaffPassword();
                                      });
                                    },
                                  )
                                : null,
                          ),
                          validator: (v) {
                            final val = v?.trim() ?? '';
                            if (_authMode == 'cnic' && (val.length < 6 || val.length > 8)) {
                              return '6–8 chars';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  if (_authMode == 'cnic') ...[
                    const SizedBox(height: 6),
                    Text(
                      'Auto-generated from CNIC (max 8 chars). Share with staff to log in using their CNIC.',
                      style: TextStyle(fontSize: 11, color: AppTheme.muted(context)),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 24),

              // Save Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryCtaBg(context),
                    foregroundColor: AppTheme.primaryCtaFg(context),
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  onPressed: (_isSaving || _hasSubmitted) ? null : _submit,
                  icon: _isSaving
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: AppTheme.primaryCtaFg(context), strokeWidth: 2))
                      : const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: Text(
                    _isSaving ? 'Registering...' : 'Register Staff Member',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.bentoBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.brand(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
                ),
              ),
            ],
          ),
          Divider(height: 20, color: AppTheme.bentoBorder(context)),
          ...children,
        ],
      ),
    );
  }

  Widget _roleOption({required String roleKey, required String label, required String desc}) {
    final isSel = _role == roleKey;
    final brandColor = AppTheme.brand(context);
    final borderColor = AppTheme.bentoBorder(context);

    return GestureDetector(
      onTap: () => setState(() => _role = roleKey),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSel ? AppTheme.brandSoftBg(context) : AppTheme.iconTileBg(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSel ? brandColor : borderColor, width: isSel ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: 15,
                  color: isSel ? brandColor : AppTheme.muted(context),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isSel ? brandColor : AppTheme.headline(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(desc, style: TextStyle(fontSize: 10, color: AppTheme.muted(context), height: 1.15)),
          ],
        ),
      ),
    );
  }

  Widget _authModeOption({required String modeKey, required IconData icon, required String label}) {
    final isSel = _authMode == modeKey;
    final brandColor = AppTheme.brand(context);
    final borderColor = AppTheme.bentoBorder(context);

    return GestureDetector(
      onTap: () {
        if (_authMode == modeKey) return;
        setState(() {
          _authMode = modeKey;
          if (modeKey == 'cnic') {
            _passwordCtrl.text = _generateStaffPassword();
          } else {
            _passwordCtrl.text = 'Teacher@123';
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isSel ? AppTheme.brandSoftBg(context) : AppTheme.iconTileBg(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSel ? brandColor : borderColor, width: isSel ? 1.5 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isSel ? brandColor : AppTheme.muted(context)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: isSel ? brandColor : AppTheme.headline(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
