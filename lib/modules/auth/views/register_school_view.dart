import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../auth_controller.dart';

/// Editorial + Soft Bento Grid School Registration View with Light & Dark Theme support.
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
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: canvas,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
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
            Expanded(
              child: Text(
                'Registration Complete',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: headline),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: bentoBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.school_rounded, color: AppTheme.brand(context), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${result.schoolName} (${result.schoolCode})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: headline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your school workspace is ready. Sign in with your email and password to get started.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: muted),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryCtaBg(context),
                foregroundColor: AppTheme.primaryCtaFg(context),
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, {
                  'identifier': _emailCtrl.text.trim(),
                  'emis': _emisCodeCtrl.text.trim(),
                });
              },
              child: const Text('Continue to Sign In', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();
    final themeCtrl = Get.find<ThemeController>();
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(context),
      child: Scaffold(
        backgroundColor: canvas,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Minimalist Top Navigation Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bentoBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: bentoBorder),
                        ),
                        child: Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: headline),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: bentoBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: bentoBorder),
                      ),
                      child: Text(
                        'School Onboarding',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: headline,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Obx(() => GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            themeCtrl.toggleTheme();
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: bentoBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: bentoBorder),
                            ),
                            child: Icon(
                              themeCtrl.isDark.value ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
                              size: 16,
                              color: headline,
                            ),
                          ),
                        )),
                  ],
                ),
              ),

              // 2. Scrollable Editorial Form Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Material 3 Title Large Headline
                            Text(
                              'Register Your School',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: headline,
                                letterSpacing: -0.4,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Set up official attendance registers, faculty workspace, and parent portal access.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: muted,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Obx(() {
                              final err = controller.errorMessage.value;
                              if (err.isEmpty) return const SizedBox.shrink();
                              return Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Theme.of(context).colorScheme.error.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 18,
                                      color: Theme.of(context).colorScheme.onErrorContainer,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        err,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).colorScheme.onErrorContainer,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),

                            // Bento Section 1: School Information
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: bentoBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: bentoBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _bentoSectionTitle(
                                    context: context,
                                    step: '01',
                                    title: 'Institution Details',
                                    icon: Icons.domain_rounded,
                                    accent: brand,
                                  ),
                                  const SizedBox(height: 12),
                                  _buildField(
                                    context: context,
                                    controller: _schoolNameCtrl,
                                    label: 'School Name',
                                    hint: 'e.g. GPS Gulbahar No. 1',
                                    icon: Icons.school_outlined,
                                    capitalization: TextCapitalization.words,
                                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter school name' : null,
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: _buildField(
                                          context: context,
                                          controller: _emisCodeCtrl,
                                          label: 'EMIS / Code',
                                          hint: 'e.g. 12405',
                                          icon: Icons.tag_rounded,
                                          capitalization: TextCapitalization.characters,
                                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 3,
                                        child: _buildField(
                                          context: context,
                                          controller: _districtCtrl,
                                          label: 'District',
                                          hint: 'e.g. Peshawar',
                                          icon: Icons.location_city_rounded,
                                          capitalization: TextCapitalization.words,
                                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _buildField(
                                    context: context,
                                    controller: _tehsilCtrl,
                                    label: 'Area / Tehsil',
                                    hint: 'e.g. City Peshawar',
                                    icon: Icons.location_on_outlined,
                                    capitalization: TextCapitalization.words,
                                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Bento Section 2: Administrator & Security
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: bentoBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: bentoBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _bentoSectionTitle(
                                    context: context,
                                    step: '02',
                                    title: 'Head Teacher / Admin Account',
                                    icon: Icons.verified_user_outlined,
                                    accent: const Color(0xFF16A34A),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildField(
                                    context: context,
                                    controller: _headTeacherNameCtrl,
                                    label: 'Head Teacher Full Name',
                                    hint: 'Enter full name',
                                    icon: Icons.person_outline_rounded,
                                    capitalization: TextCapitalization.words,
                                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter name' : null,
                                  ),
                                  const SizedBox(height: 10),
                                  _buildField(
                                    context: context,
                                    controller: _emailCtrl,
                                    label: 'Official Email Address',
                                    hint: 'admin@school.edu.pk',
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
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildField(
                                          context: context,
                                          controller: _passCtrl,
                                          label: 'Password',
                                          hint: 'Min 6 chars',
                                          icon: Icons.lock_outline_rounded,
                                          obscure: _obscurePass,
                                          suffix: IconButton(
                                            icon: Icon(
                                              _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                              size: 17,
                                              color: muted,
                                            ),
                                            onPressed: () => setState(() => _obscurePass = !_obscurePass),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                          validator: (v) =>
                                              (v == null || v.trim().length < 6) ? 'Min 6 chars' : null,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _buildField(
                                          context: context,
                                          controller: _confirmPassCtrl,
                                          label: 'Confirm',
                                          hint: 'Re-enter',
                                          icon: Icons.lock_clock_outlined,
                                          obscure: _obscureConfirmPass,
                                          suffix: IconButton(
                                            icon: Icon(
                                              _obscureConfirmPass
                                                  ? Icons.visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                              size: 17,
                                              color: muted,
                                            ),
                                            onPressed: () =>
                                                setState(() => _obscureConfirmPass = !_obscureConfirmPass),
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
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Pinned Pill-Shaped Primary CTA
              Container(
                color: canvas,
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Obx(() {
                      final loading = controller.isLoading.value;
                      return SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryCtaBg(context),
                            foregroundColor: AppTheme.primaryCtaFg(context),
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: loading ? null : () => _handleSubmit(controller),
                          child: loading
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.primaryCtaFg(context),
                                  ),
                                )
                              : const Text(
                                  'Register School',
                                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                ),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Text(
                        'Already Have An Account? Sign In',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: headline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bentoSectionTitle({
    required BuildContext context,
    required String step,
    required String title,
    required IconData icon,
    required Color accent,
  }) {
    final headline = AppTheme.headline(context);
    final iconTileBg = AppTheme.iconTileBg(context);

    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: iconTileBg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: accent),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: headline),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: iconTileBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            step,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
          ),
        ),
      ],
    );
  }

  Widget _buildField({
    required BuildContext context,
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
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final iconTileBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return TextFormField(
      controller: controller,
      textCapitalization: capitalization,
      keyboardType: keyboardType,
      obscureText: obscure,
      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: headline),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 18, color: muted),
        suffixIcon: suffix,
        filled: true,
        fillColor: iconTileBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: bentoBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: bentoBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: headline, width: 1.4),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        labelStyle: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(fontSize: 12, color: muted.withValues(alpha: 0.6)),
      ),
      validator: validator,
    );
  }
}
