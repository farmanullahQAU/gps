import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../auth_controller.dart';

/// Professional School Registration View
class RegisterSchoolView extends StatefulWidget {
  const RegisterSchoolView({super.key});

  @override
  State<RegisterSchoolView> createState() => _RegisterSchoolViewState();
}

class _RegisterSchoolViewState extends State<RegisterSchoolView> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _schoolNameCtrl = TextEditingController();
  final TextEditingController _emisCodeCtrl = TextEditingController();
  final TextEditingController _districtCtrl = TextEditingController();
  final TextEditingController _tehsilCtrl = TextEditingController();
  final TextEditingController _headTeacherNameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirmPass = true;

  @override
  void dispose() {
    _schoolNameCtrl.dispose();
    _emisCodeCtrl.dispose();
    _districtCtrl.dispose();
    _tehsilCtrl.dispose();
    _headTeacherNameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit(AuthController controller) async {
    if (!_formKey.currentState!.validate()) return;

    final result = await controller.registerSchool(
      schoolName: _schoolNameCtrl.text.trim(),
      schoolCode: _emisCodeCtrl.text.trim().toUpperCase(),
      adminName: _headTeacherNameCtrl.text.trim(),
      adminPhone: '',
      adminEmail: _emailCtrl.text.trim().toLowerCase(),
      adminPassword: _passCtrl.text,
      adminPin: '1234',
      district: _districtCtrl.text.trim(),
      tehsil: _tehsilCtrl.text.trim(),
    );

    if (result != null && mounted) {
      _showSuccessDialog(context, result);
    }
  }

  void _showSuccessDialog(BuildContext context, dynamic result) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Registration Complete',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.school_rounded, color: Color(0xFF15803D), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${result.schoolName} (${result.schoolCode})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Your school has been registered successfully. Sign in with your email and password to get started.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.login_rounded, size: 18),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, {
                  'identifier': _emailCtrl.text.trim(),
                  'emis': _emisCodeCtrl.text.trim(),
                });
              },
              label: const Text('Sign In Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F5132), Color(0xFF064E3B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Text(
                        'Register Your School',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),

              // Scrollable form content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 500),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.domain_add_rounded, color: Colors.white, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Create a new school account',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Set up attendance management for your institution',
                                          style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.7)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Main form card
                            Card(
                              elevation: 8,
                              shadowColor: Colors.black26,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Section 1: School Info
                                    _buildSectionHeader('School Information', Icons.school_outlined, '1'),
                                    const SizedBox(height: 12),

                                    _buildField(
                                      controller: _schoolNameCtrl,
                                      label: 'School Name',
                                      hint: 'e.g. GPS Gulbahar No.1',
                                      icon: Icons.domain_rounded,
                                      capitalization: TextCapitalization.words,
                                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter school name' : null,
                                    ),
                                    const SizedBox(height: 10),

                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: _buildField(
                                            controller: _emisCodeCtrl,
                                            label: 'School Code (EMIS)',
                                            hint: 'e.g. 12405',
                                            icon: Icons.tag_rounded,
                                            capitalization: TextCapitalization.characters,
                                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 2,
                                          child: _buildField(
                                            controller: _districtCtrl,
                                            label: 'District',
                                            hint: 'e.g. Peshawar',
                                            icon: Icons.location_city_rounded,
                                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    _buildField(
                                      controller: _tehsilCtrl,
                                      label: 'Area / Tehsil',
                                      hint: 'e.g. City Peshawar',
                                      icon: Icons.location_on_outlined,
                                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                    ),

                                    const SizedBox(height: 18),

                                    // Section 2: Admin Account
                                    _buildSectionHeader('Admin Account', Icons.person_outline_rounded, '2'),
                                    const SizedBox(height: 12),

                                    _buildField(
                                      controller: _headTeacherNameCtrl,
                                      label: 'Head Teacher Name',
                                      hint: 'Full name',
                                      icon: Icons.badge_outlined,
                                      capitalization: TextCapitalization.words,
                                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter name' : null,
                                    ),
                                    const SizedBox(height: 10),

                                    _buildField(
                                      controller: _emailCtrl,
                                      label: 'Email Address',
                                      hint: 'your@email.com',
                                      icon: Icons.email_outlined,
                                      keyboardType: TextInputType.emailAddress,
                                      validator: (v) {
                                        final val = v?.trim() ?? '';
                                        if (val.isEmpty) return 'Email is required';
                                        final emailRegex = RegExp(r'^[\w\.\-]+@[\w\.\-]+\.\w{2,}$');
                                        if (!emailRegex.hasMatch(val)) return 'Enter a valid email';
                                        return null;
                                      },
                                    ),

                                    const SizedBox(height: 18),

                                    // Section 3: Password
                                    _buildSectionHeader('Set Password', Icons.lock_outline_rounded, '3'),
                                    const SizedBox(height: 12),

                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildField(
                                            controller: _passCtrl,
                                            label: 'Password',
                                            hint: 'Min 6 characters',
                                            icon: Icons.lock_outline_rounded,
                                            obscure: _obscurePass,
                                            suffix: IconButton(
                                              icon: Icon(
                                                _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                                size: 18,
                                              ),
                                              onPressed: () => setState(() => _obscurePass = !_obscurePass),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            validator: (v) => (v == null || v.trim().length < 6) ? 'Min 6 chars' : null,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _buildField(
                                            controller: _confirmPassCtrl,
                                            label: 'Confirm',
                                            hint: 'Re-enter',
                                            icon: Icons.lock_clock_outlined,
                                            obscure: _obscureConfirmPass,
                                            suffix: IconButton(
                                              icon: Icon(
                                                _obscureConfirmPass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                                size: 18,
                                              ),
                                              onPressed: () => setState(() => _obscureConfirmPass = !_obscureConfirmPass),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            validator: (v) {
                                              if (v == null || v.isEmpty) return 'Confirm';
                                              if (v != _passCtrl.text) return 'Mismatch';
                                              return null;
                                            },
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 20),

                                    // Submit
                                    Obx(() {
                                      if (controller.isLoading.value) {
                                        return const Center(
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(vertical: 6),
                                            child: CircularProgressIndicator(),
                                          ),
                                        );
                                      }

                                      return SizedBox(
                                        height: 48,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primaryDark,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            elevation: 2,
                                          ),
                                          icon: const Icon(Icons.domain_add_rounded, size: 18),
                                          onPressed: () => _handleSubmit(controller),
                                          label: const Text(
                                            'REGISTER SCHOOL',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, letterSpacing: 0.5),
                                          ),
                                        ),
                                      );
                                    }),

                                    const SizedBox(height: 10),

                                    Center(
                                      child: TextButton(
                                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text(
                                          'Already registered? Sign In',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, String step) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primaryDark,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              step,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 15, color: AppColors.primaryDark),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
        ),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: Colors.grey.shade200, height: 1)),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextCapitalization capitalization = TextCapitalization.none,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      textCapitalization: capitalization,
      keyboardType: keyboardType,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 18, color: Colors.grey.shade600),
        suffixIcon: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        labelStyle: const TextStyle(fontSize: 12.5),
        hintStyle: TextStyle(fontSize: 11, color: Colors.grey.shade400),
      ),
      validator: validator,
    );
  }
}
