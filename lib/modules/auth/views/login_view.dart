import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/auth_repository.dart';
import '../auth_controller.dart';
import '../../home/views/main_navigation_shell.dart';
import '../../parent/parent_controller.dart';
import '../../parent/views/parent_portal_view.dart';
import 'register_school_view.dart';
import 'request_password_reset_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  bool _obscurePassword = true;
  bool _useFullSignIn = true;
  bool _isAuthenticating = false;

  final _signInFormKey = GlobalKey<FormState>();
  final TextEditingController _loginIdentifierCtrl = TextEditingController();
  final TextEditingController _loginEmisCtrl = TextEditingController();
  final TextEditingController _loginPassCtrl = TextEditingController();
  final TextEditingController _quickPinCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final controller = Get.find<AuthController>();
    final current = controller.currentUser.value;
    _useFullSignIn = (current == null || current.name.isEmpty);
  }

  @override
  void dispose() {
    _loginIdentifierCtrl.dispose();
    _loginEmisCtrl.dispose();
    _loginPassCtrl.dispose();
    _quickPinCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Editorial + Bento Parent CNIC Login Sheet
  // ---------------------------------------------------------------------------
  void _showParentCnicLoginSheet() {
    final cnicCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool obscure = true;
    final parentCtrl = Get.isRegistered<ParentController>()
        ? Get.find<ParentController>()
        : Get.put(ParentController());
    parentCtrl.errorMessage.value = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.canvas(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) {
          final bentoBg = AppTheme.bentoBg(context);
          final bentoBorder = AppTheme.bentoBorder(context);
          final headline = AppTheme.headline(context);
          final muted = AppTheme.muted(context);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.brandSoftBg(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'FAMILY ACCESS • والدین پورٹل',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.onBrandSoftBg(context),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Parent Portal Login',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: headline,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter Father/Guardian CNIC to view all your children. First time? Use your child\'s Roll Number as password.',
                  style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: cnicCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontSize: 14, color: headline, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'Father / Guardian CNIC',
                    hintText: '17301-1234567-1',
                    prefixIcon: Icon(Icons.credit_card_rounded, size: 19, color: muted),
                    filled: true,
                    fillColor: bentoBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: bentoBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: bentoBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  style: TextStyle(fontSize: 14, color: headline, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'Password (or Child Roll No)',
                    prefixIcon: Icon(Icons.lock_outline_rounded, size: 19, color: muted),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 18,
                        color: muted,
                      ),
                      onPressed: () => setModal(() => obscure = !obscure),
                    ),
                    filled: true,
                    fillColor: bentoBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: bentoBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: bentoBorder),
                    ),
                  ),
                ),
                Obx(() {
                  final err = parentCtrl.errorMessage.value;
                  if (err.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      err,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
                    ),
                  );
                }),
                const SizedBox(height: 18),
                Obx(() {
                  final loading = parentCtrl.isLoading.value;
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
                      onPressed: loading
                          ? null
                          : () async {
                              final ok = await parentCtrl.loginWithCnic(
                                cnic: cnicCtrl.text,
                                password: passCtrl.text,
                              );
                              if (ok && ctx.mounted) {
                                Navigator.pop(ctx);
                                Get.offAll(() => const ParentPortalView());
                              }
                            },
                      child: loading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: AppTheme.primaryCtaFg(context),
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Sign In to Parent Portal',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                            ),
                    ),
                  );
                }),
              ],
            ),
          );
        },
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(context),
      child: Scaffold(
        backgroundColor: canvas,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Minimalist Top Header Bar (Brand Capsule + Parent Pill + Theme Toggle)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Row(
                  children: [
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

              // 2. Scrollable Editorial Body + Soft Bento Form + 2-Column Bento Quick Cards
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Obx(() {
                        final cachedUser = controller.currentUser.value;
                        final hasCached = cachedUser != null && cachedUser.name.isNotEmpty;
                        final isQuickPin = hasCached && !_useFullSignIn && !_isAuthenticating;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // One UI Brand Logo Squircle
                            Container(
                              width: 60,
                              height: 60,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Calm One UI Heading
                            Text(
                              isQuickPin
                                  ? 'Welcome back, ${cachedUser.name}'
                                  : 'Sign in to MaktabFlow',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: headline,
                                letterSpacing: -0.5,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isQuickPin
                                  ? 'Enter your 4-digit offline PIN or use biometrics to unlock.'
                                  : 'School attendance, registers & administration.',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: muted,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Samsung One UI Borderless 24px Squircle Auth Card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppTheme.surface(context),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: isQuickPin
                                  ? _buildQuickPinUnlockCard(context, controller, cachedUser)
                                  : _buildSignInForm(
                                      context,
                                      controller,
                                      showSwitchBack: hasCached && !_isAuthenticating,
                                    ),
                            ),

                            const SizedBox(height: 12),

                            // 2-Column Bento Quick Access Tiles (Parent Portal & Register School)
                            Row(
                              children: [
                                Expanded(
                                  child: _authBentoTile(
                                    context: context,
                                    icon: Icons.family_restroom_rounded,
                                    iconColor: AppTheme.brand(context),
                                    title: 'Parent Portal',
                                    subtitle: 'CNIC & Roll # Login',
                                    onTap: _showParentCnicLoginSheet,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _authBentoTile(
                                    context: context,
                                    icon: Icons.domain_add_rounded,
                                    iconColor: AppColors.present,
                                    title: 'New School?',
                                    subtitle: 'Register institution',
                                    onTap: () async {
                                      final result = await Navigator.push<Map<String, String>>(
                                        context,
                                        MaterialPageRoute(builder: (_) => const RegisterSchoolView()),
                                      );
                                      if (result != null) {
                                        setState(() {
                                          if (result['identifier'] != null) {
                                            _loginIdentifierCtrl.text = result['identifier']!;
                                          }
                                          if (result['emis'] != null) {
                                            _loginEmisCtrl.text = result['emis']!;
                                          }
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }),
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

  Widget _authBentoTile({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final iconTileBg = AppTheme.iconTileBg(context);
    final brand = AppTheme.brand(context);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        height: 98,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bentoBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: bentoBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconTileBg,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: brand,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.arrow_outward_rounded, size: 13, color: AppTheme.primaryCtaFg(context)),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: headline,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Fast offline PIN & Biometric unlock inside the Soft Bento Card
  Widget _buildQuickPinUnlockCard(BuildContext context, AuthController controller, UserModel user) {
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final iconTileBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _quickPinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, letterSpacing: 12, fontWeight: FontWeight.w800, color: headline),
          decoration: InputDecoration(
            labelText: '4-Digit Offline PIN',
            hintText: '••••',
            counterText: '',
            filled: true,
            fillColor: iconTileBg,
            prefixIcon: Icon(Icons.pin_rounded, color: muted, size: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: bentoBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: bentoBorder),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Obx(() {
          final isLoading = controller.isLoading.value || _isAuthenticating;
          return SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryCtaBg(context),
                foregroundColor: AppTheme.primaryCtaFg(context),
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: isLoading
                  ? null
                  : () async {
                      final pin = _quickPinCtrl.text.trim();
                      if (pin.length < 4) {
                        Get.snackbar(
                          'Invalid PIN',
                          'Please enter your 4-digit PIN (default: 1234)',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                        return;
                      }
                      setState(() => _isAuthenticating = true);
                      try {
                        final ok = await controller.unlockWithPin(pin);
                        if (ok) {
                          Get.offAll(() => const MainNavigationShell());
                        } else {
                          if (mounted) setState(() => _isAuthenticating = false);
                          Get.snackbar(
                            'Incorrect PIN',
                            'The PIN entered is incorrect. Default is 1234 or tap Switch User below.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        }
                      } catch (_) {
                        if (mounted) setState(() => _isAuthenticating = false);
                      }
                    },
              child: isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryCtaFg(context),
                      ),
                    )
                  : const Text(
                      'Unlock Portal',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                    ),
            ),
          );
        }),
        Obx(() {
          final enabled = controller.isBiometricEnabled.value;
          if (!enabled) return const SizedBox.shrink();
          final isLoading = controller.isLoading.value || _isAuthenticating;
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: headline,
                  side: BorderSide(color: bentoBorder),
                  shape: const StadiumBorder(),
                  backgroundColor: iconTileBg,
                ),
                icon: const Icon(Icons.fingerprint_rounded, size: 20),
                label: const Text(
                  'Unlock with Fingerprint',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                onPressed: isLoading
                    ? null
                    : () async {
                        setState(() => _isAuthenticating = true);
                        try {
                          final ok = await controller.loginWithBiometrics();
                          if (ok) {
                            Get.offAll(() => const MainNavigationShell());
                          } else {
                            if (mounted) setState(() => _isAuthenticating = false);
                          }
                        } catch (_) {
                          if (mounted) setState(() => _isAuthenticating = false);
                        }
                      },
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () {
              setState(() {
                _useFullSignIn = true;
                _isAuthenticating = false;
                _loginIdentifierCtrl.text = user.email.isNotEmpty ? user.email : '';
              });
            },
            child: Text(
              'Switch Account or Sign In with Password',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: headline),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _bentoFieldDecoration({
    required BuildContext context,
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    final muted = AppTheme.muted(context);
    final headline = AppTheme.headline(context);
    final iconTileBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600),
      hintStyle: TextStyle(fontSize: 13, color: muted.withValues(alpha: 0.6)),
      prefixIcon: Icon(icon, color: headline, size: 19),
      suffixIcon: suffix,
      filled: true,
      fillColor: iconTileBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: bentoBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: bentoBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: headline, width: 1.4),
      ),
    );
  }

  Widget _buildSignInForm(BuildContext context, AuthController controller, {bool showSwitchBack = false}) {
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final iconTileBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return Form(
      key: _signInFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showSwitchBack)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _useFullSignIn = false;
                      _isAuthenticating = false;
                    });
                  },
                  child: Text(
                    'Use 4-Digit PIN →',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: headline),
                  ),
                ),
              ),
            ),

          // Email Address or CNIC
          TextFormField(
            controller: _loginIdentifierCtrl,
            enabled: !_isAuthenticating,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            textInputAction: TextInputAction.next,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: headline),
            decoration: _bentoFieldDecoration(
              context: context,
              label: 'Email or CNIC',
              hint: 'Email or CNIC',
              icon: Icons.badge_outlined,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter your email or CNIC';
              }
              final val = v.trim();
              final digitsOnly = val.replaceAll(RegExp(r'[^0-9]'), '');
              final isValidEmail = val.contains('@') && val.contains('.') && val.length >= 5;
              final isValidCnic = digitsOnly.length == 13 && !val.contains('@');
              if (!isValidEmail && !isValidCnic) {
                return 'Enter a valid email or 13-digit CNIC';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

          // Password Field
          TextFormField(
            controller: _loginPassCtrl,
            obscureText: _obscurePassword,
            enabled: !_isAuthenticating,
            autofillHints: const [AutofillHints.password],
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: headline),
            decoration: _bentoFieldDecoration(
              context: context,
              label: 'Password',
              hint: 'Enter your password',
              icon: Icons.lock_outline_rounded,
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: muted,
                  size: 19,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Please enter your password';
              }
              return null;
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.only(top: 6, bottom: 2),
              ),
              onPressed: _isAuthenticating ? null : () => _openForgotPasswordDialog(context, controller),
              child: Text(
                'Forgot password?',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: headline,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Pill-Shaped Primary Sign In CTA (Matches Mockup)
          Obx(() {
            final isLoading = _isAuthenticating || controller.isLoading.value;
            return SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryCtaBg(context),
                  foregroundColor: AppTheme.primaryCtaFg(context),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                onPressed: isLoading
                    ? null
                    : () async {
                        if (!_signInFormKey.currentState!.validate()) return;

                        final email = _loginIdentifierCtrl.text.trim();
                        final pass = _loginPassCtrl.text;

                        setState(() {
                          _isAuthenticating = true;
                          _useFullSignIn = true;
                        });

                        try {
                          final ok = await controller.login(
                            identifier: email,
                            password: pass,
                          );
                          if (ok) {
                            Get.offAll(() => const MainNavigationShell());
                          } else if (controller.multipleSchoolTenants.isNotEmpty) {
                            if (mounted) {
                              setState(() => _isAuthenticating = false);
                              if (context.mounted) {
                                _showSchoolWorkspaceSelector(context, controller, email, pass);
                              }
                            }
                          } else {
                            if (mounted) {
                              setState(() => _isAuthenticating = false);
                            }
                          }
                        } catch (_) {
                          if (mounted) {
                            setState(() => _isAuthenticating = false);
                          }
                        }
                      },
                child: isLoading
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryCtaFg(context),
                        ),
                      )
                    : const Text(
                        'Sign In',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
              ),
            );
          }),

          // Biometric Quick Unlock
          Obx(() {
            final enabled = controller.isBiometricEnabled.value;
            final userMeta = controller.biometricUserInfo;
            if (!enabled) return const SizedBox.shrink();

            final isLoading = _isAuthenticating || controller.isLoading.value;
            final userName = userMeta['name'];
            final displayName = (userName != null && userName.isNotEmpty) ? ' ($userName)' : '';

            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: headline,
                    side: BorderSide(color: bentoBorder),
                    shape: const StadiumBorder(),
                    backgroundColor: iconTileBg,
                  ),
                  icon: const Icon(Icons.fingerprint_rounded, size: 20),
                  label: Text(
                    'Unlock with Biometrics$displayName',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          setState(() => _isAuthenticating = true);
                          try {
                            final ok = await controller.loginWithBiometrics();
                            if (ok) {
                              Get.offAll(() => const MainNavigationShell());
                            } else {
                              if (mounted) setState(() => _isAuthenticating = false);
                            }
                          } catch (_) {
                            if (mounted) setState(() => _isAuthenticating = false);
                          }
                        },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showSchoolWorkspaceSelector(
    BuildContext context,
    AuthController controller,
    String identifier,
    String password,
  ) {
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select School Workspace',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
            ),
            const SizedBox(height: 2),
            Text(
              'Your account is enrolled in multiple institutions:',
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: controller.multipleSchoolTenants.length,
                separatorBuilder: (ctx, _) => const SizedBox(height: 8),
                itemBuilder: (ctx, index) {
                  final school = controller.multipleSchoolTenants[index];
                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    tileColor: bentoBg,
                    leading: Icon(Icons.school_outlined, color: AppTheme.brand(context)),
                    title: Text(
                      school.schoolName,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: headline),
                    ),
                    subtitle: Text(
                      '${school.schoolCode} • ${school.userRole.toUpperCase()}',
                      style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: muted),
                    onTap: () async {
                      Navigator.pop(ctx);
                      setState(() {
                        _isAuthenticating = true;
                        _useFullSignIn = true;
                      });
                      try {
                        final ok = await controller.login(
                          identifier: identifier,
                          emisCode: school.schoolCode,
                          password: password,
                        );
                        if (ok) {
                          Get.offAll(() => const MainNavigationShell());
                        } else {
                          if (mounted) setState(() => _isAuthenticating = false);
                        }
                      } catch (_) {
                        if (mounted) setState(() => _isAuthenticating = false);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openForgotPasswordDialog(BuildContext context, AuthController controller) {
    Get.to(() => RequestPasswordResetView(initialCnic: _loginIdentifierCtrl.text.trim()));
  }
}
