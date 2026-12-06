import 'dart:async';
import 'dart:ui' as ui;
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
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Forgot Password',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (ctx, anim1, anim2) {
        return _ForgotPasswordDialog(
          initialIdentifier: _loginIdentifierCtrl.text.trim(),
          initialEmis: _loginEmisCtrl.text.trim(),
          controller: controller,
          onPasswordResetSuccess: (identifier, newPassword) {
            setState(() {
              _loginIdentifierCtrl.text = identifier;
              _loginPassCtrl.text = newPassword;
            });
          },
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curve = CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic);
        return AnimatedBuilder(
          animation: curve,
          builder: (context, _) {
            final blurVal = 10.0 * curve.value;
            return BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: blurVal > 0 ? blurVal : 0.001,
                sigmaY: blurVal > 0 ? blurVal : 0.001,
              ),
              child: FadeTransition(
                opacity: curve,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.90, end: 1.0).animate(curve),
                  child: child,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Industry-Standard Professional Multi-Tenant Password Recovery Dialog
class _ForgotPasswordDialog extends StatefulWidget {
  final String initialIdentifier;
  final String initialEmis;
  final AuthController controller;
  final Function(String identifier, String newPassword) onPasswordResetSuccess;

  const _ForgotPasswordDialog({
    required this.initialIdentifier,
    required this.initialEmis,
    required this.controller,
    required this.onPasswordResetSuccess,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  // Mode: 0 = Via Email (OTP), 1 = Via Security PIN (Offline)
  int _recoveryMode = 0;

  // Email Flow Step: 0 = Enter Email, 1 = Verify Code & Set Password, 2 = Success
  int _emailStep = 0;
  bool _isLoading = false;

  // Resend Countdown Timer for Email OTP
  Timer? _resendTimer;
  int _resendCountdown = 60;
  bool _canResend = false;

  // Multi-School Options (if user exists in multiple schools)
  List<SchoolTenantOption> _matchingSchools = [];
  SchoolTenantOption? _selectedSchool;

  final _emailStep1FormKey = GlobalKey<FormState>();
  final _emailStep2FormKey = GlobalKey<FormState>();
  final _cnicFormKey = GlobalKey<FormState>();

  late TextEditingController _emisCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _cnicCtrl;
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();
  final TextEditingController _currentPinCtrl = TextEditingController();
  final TextEditingController _cnicNewPassCtrl = TextEditingController();
  final TextEditingController _cnicConfirmPassCtrl = TextEditingController();

  bool _obscureNewPass = true;
  bool _obscureConfirmPass = true;
  bool _obscureCurrentPin = true;
  bool _obscureCnicNewPass = true;
  bool _obscureCnicConfirmPass = true;

  @override
  void initState() {
    super.initState();
    _emisCtrl = TextEditingController(text: widget.initialEmis);
    
    final initial = widget.initialIdentifier.trim();
    final isEmail = initial.contains('@');
    _emailCtrl = TextEditingController(text: isEmail ? initial : '');
    _cnicCtrl = TextEditingController(text: !isEmail ? initial : '');
    
    // Automatically default to CNIC tab if the user typed a CNIC or numeric identifier in login
    if (!isEmail && initial.isNotEmpty) {
      _recoveryMode = 1;
    }
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() {
      _resendCountdown = 60;
      _canResend = false;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 1) {
        setState(() => _resendCountdown--);
      } else {
        _resendTimer?.cancel();
        setState(() => _canResend = true);
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emisCtrl.dispose();
    _emailCtrl.dispose();
    _cnicCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    _currentPinCtrl.dispose();
    _cnicNewPassCtrl.dispose();
    _cnicConfirmPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSuccess = _emailStep == 2;
    final surfaceColor = AppTheme.surface(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);
    final isDark = AppTheme.isDark(context);

    return AlertDialog(
      backgroundColor: surfaceColor,
      surfaceTintColor: Colors.transparent,
      elevation: 20,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.6 : 0.25),
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      actionsOverflowButtonSpacing: 8,
      actionsOverflowDirection: VerticalDirection.down,
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 14, 0),
      contentPadding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: brandSoftBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isSuccess
                  ? Icons.check_circle_rounded
                  : _recoveryMode == 1
                      ? Icons.badge_outlined
                      : Icons.lock_reset_rounded,
              color: isSuccess ? const Color(0xFF15803D) : brandColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSuccess ? 'Password Updated' : 'Reset Password',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: headlineColor),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 18, color: mutedColor),
            onPressed: () => Navigator.pop(context),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isSuccess) ...[
                // Clean Method Selector Segmented Tabs
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: bentoBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            if (_recoveryMode != 0) {
                              setState(() {
                                _recoveryMode = 0;
                                _emailStep = 0;
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _recoveryMode == 0 ? surfaceColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: _recoveryMode == 0 && !isDark
                                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1))]
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.email_outlined,
                                  size: 15,
                                  color: _recoveryMode == 0 ? brandColor : mutedColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Via Email',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: _recoveryMode == 0 ? FontWeight.bold : FontWeight.w500,
                                    color: _recoveryMode == 0 ? brandColor : mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            if (_recoveryMode != 1) {
                              setState(() {
                                _recoveryMode = 1;
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _recoveryMode == 1 ? surfaceColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: _recoveryMode == 1 && !isDark
                                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1))]
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.badge_outlined,
                                  size: 15,
                                  color: _recoveryMode == 1 ? brandColor : mutedColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Via PIN (Offline)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: _recoveryMode == 1 ? FontWeight.bold : FontWeight.w500,
                                    color: _recoveryMode == 1 ? brandColor : mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Content based on tab & step
              if (isSuccess)
                _buildSuccessView()
              else if (_recoveryMode == 0)
                _emailStep == 0 ? _buildEmailStep1() : _buildEmailStep2()
              else
                _buildCnicRecoveryForm(),
            ],
          ),
        ),
      ),
      actions: _buildActions(),
    );
  }

  // --- METHOD 1: VIA EMAIL (OTP) ---
  Widget _buildEmailStep1() {
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final onBrandSoftBg = AppTheme.onBrandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final surfaceColor = AppTheme.surface(context);

    return Form(
      key: _emailStep1FormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter your registered email address to receive a 6-digit security code.',
            style: TextStyle(fontSize: 12, height: 1.4, color: mutedColor),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'Email *',
              hintText: 'Email address',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              prefixIcon: Icon(Icons.email_outlined, size: 18, color: brandColor),
              filled: true,
              fillColor: iconBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter your email address';
              }
              if (!v.contains('@')) {
                return 'Please enter a valid email address';
              }
              return null;
            },
          ),
          if (_matchingSchools.length > 1) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: brandSoftBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: brandColor.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select Your School',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: onBrandSoftBg),
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<SchoolTenantOption>(
                    initialValue: _selectedSchool,
                    isExpanded: true,
                    dropdownColor: surfaceColor,
                    style: TextStyle(fontSize: 12, color: headlineColor),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: iconBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
                    ),
                    items: _matchingSchools.map((s) {
                      return DropdownMenuItem<SchoolTenantOption>(
                        value: s,
                        child: Text('${s.schoolName} (${s.schoolCode})', style: TextStyle(fontSize: 12, color: headlineColor)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedSchool = val;
                        if (val != null) _emisCtrl.text = val.schoolCode;
                      });
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmailStep2() {
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);
    final brandSoftBg = AppTheme.brandSoftBg(context);
    final onBrandSoftBg = AppTheme.onBrandSoftBg(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return Form(
      key: _emailStep2FormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: brandSoftBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: brandColor.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.mark_email_read_outlined, size: 16, color: brandColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Code sent to: ${_emailCtrl.text.trim()}',
                    style: TextStyle(fontSize: 11, color: onBrandSoftBg, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _emailStep = 0),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    minimumSize: Size.zero,
                    foregroundColor: brandColor,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Change', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: 10,
              color: headlineColor,
            ),
            decoration: InputDecoration(
              labelText: '6-Digit Verification Code *',
              labelStyle: TextStyle(color: mutedColor),
              hintText: '••••••',
              hintStyle: TextStyle(color: mutedColor.withValues(alpha: 0.5), letterSpacing: 10),
              helperText: 'Check your email inbox or spam folder',
              helperStyle: TextStyle(fontSize: 10.5, color: mutedColor),
              counterText: '',
              filled: true,
              fillColor: iconBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: bentoBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: brandColor, width: 1.8),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            validator: (v) {
              if (v == null || v.trim().length != 6) {
                return 'Enter complete 6-digit code';
              }
              return null;
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _canResend ? _handleResendOtp : null,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _canResend ? 'Resend Code' : 'Resend code in ${_resendCountdown}s',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _canResend ? brandColor : mutedColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _newPassCtrl,
            obscureText: _obscureNewPass,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'New Password *',
              hintText: 'Min 6 chars',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.lock_outline_rounded, size: 18, color: brandColor),
              suffixIcon: IconButton(
                icon: Icon(_obscureNewPass ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16, color: mutedColor),
                onPressed: () => setState(() => _obscureNewPass = !_obscureNewPass),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) => (v == null || v.trim().length < 6) ? 'Must be at least 6 characters' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _confirmPassCtrl,
            obscureText: _obscureConfirmPass,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'Confirm Password *',
              hintText: 'Confirm',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.lock_clock_outlined, size: 18, color: brandColor),
              suffixIcon: IconButton(
                icon: Icon(_obscureConfirmPass ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16, color: mutedColor),
                onPressed: () => setState(() => _obscureConfirmPass = !_obscureConfirmPass),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please confirm new password';
              if (v != _newPassCtrl.text) return 'Passwords do not match';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // --- METHOD 2: VIA SECURITY PIN (Instant & Works Offline/Online) ---
  Widget _buildCnicRecoveryForm() {
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);
    final iconBg = AppTheme.iconTileBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);

    return Form(
      key: _cnicFormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: bentoBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 16, color: mutedColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Works offline. Enter your email and 4-digit Security PIN to instantly reset your password.',
                    style: TextStyle(fontSize: 11, color: mutedColor, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cnicCtrl,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'Email Address *',
              hintText: 'your@email.com',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.email_outlined, size: 18, color: brandColor),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter your email address';
              if (!v.contains('@')) return 'Please enter a valid email';
              return null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _currentPinCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: _obscureCurrentPin,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: '4-Digit PIN *',
              hintText: '4-digit PIN',
              counterText: '',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.pin_outlined, size: 18, color: brandColor),
              suffixIcon: IconButton(
                icon: Icon(_obscureCurrentPin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16, color: mutedColor),
                onPressed: () => setState(() => _obscureCurrentPin = !_obscureCurrentPin),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) => (v == null || v.trim().length != 4) ? 'Enter your 4-digit security PIN' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _cnicNewPassCtrl,
            obscureText: _obscureCnicNewPass,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'New Password *',
              hintText: 'Min 6 chars',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.lock_outline_rounded, size: 18, color: brandColor),
              suffixIcon: IconButton(
                icon: Icon(_obscureCnicNewPass ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16, color: mutedColor),
                onPressed: () => setState(() => _obscureCnicNewPass = !_obscureCnicNewPass),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) => (v == null || v.trim().length < 6) ? 'Must be at least 6 characters' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _cnicConfirmPassCtrl,
            obscureText: _obscureCnicConfirmPass,
            style: TextStyle(fontSize: 13, color: headlineColor),
            decoration: InputDecoration(
              labelText: 'Confirm New Password *',
              labelStyle: TextStyle(fontSize: 12.5, color: mutedColor),
              hintStyle: TextStyle(fontSize: 12.5, color: mutedColor.withValues(alpha: 0.7)),
              filled: true,
              fillColor: iconBg,
              prefixIcon: Icon(Icons.lock_clock_outlined, size: 18, color: brandColor),
              suffixIcon: IconButton(
                icon: Icon(_obscureCnicConfirmPass ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16, color: mutedColor),
                onPressed: () => setState(() => _obscureCnicConfirmPass = !_obscureCnicConfirmPass),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: bentoBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: brandColor, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please confirm new password';
              if (v != _cnicNewPassCtrl.text) return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 13, color: mutedColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Forgot your PIN? Your Head Teacher can reset your credentials from Staff Settings.',
                  style: TextStyle(fontSize: 10.5, color: mutedColor, height: 1.25),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- STEP 3: SUCCESS ---
  Widget _buildSuccessView() {
    final headlineColor = AppTheme.headline(context);
    final mutedColor = AppTheme.muted(context);
    final isDark = AppTheme.isDark(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF14532D) : const Color(0xFFDCFCE7),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check_circle_rounded, color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D), size: 40),
        ),
        const SizedBox(height: 12),
        Text(
          'Password Reset Successful',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: headlineColor),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          'Your password has been updated. You can now sign in with your new credentials.',
          style: TextStyle(fontSize: 12, height: 1.4, color: mutedColor),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  List<Widget> _buildActions() {
    final mutedColor = AppTheme.muted(context);
    final ctaBg = AppTheme.primaryCtaBg(context);
    final ctaFg = AppTheme.primaryCtaFg(context);

    if (_emailStep == 2) {
      return [
        SizedBox(
          width: double.infinity,
          height: 38,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ctaBg,
              foregroundColor: ctaFg,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final activeIdentifier = _recoveryMode == 0 ? _emailCtrl.text.trim() : _cnicCtrl.text.trim();
              final activePass = _recoveryMode == 0 ? _newPassCtrl.text : _cnicNewPassCtrl.text;
              widget.onPasswordResetSuccess(activeIdentifier, activePass);
              Navigator.pop(context);
            },
            child: const Text('Sign In Now', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
      ];
    }

    if (_recoveryMode == 1) {
      // Via CNIC & PIN
      return [
        TextButton(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            foregroundColor: mutedColor,
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(fontSize: 12.5)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ctaBg,
            foregroundColor: ctaFg,
            elevation: 0,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _isLoading ? null : _handleCnicResetSubmit,
          child: _isLoading
              ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: ctaFg, strokeWidth: 2))
              : const Text('Update Password', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ];
    }

    // Email Step 0
    if (_emailStep == 0) {
      return [
        TextButton(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            foregroundColor: mutedColor,
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(fontSize: 12.5)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ctaBg,
            foregroundColor: ctaFg,
            elevation: 0,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _isLoading ? null : _handleRequestCode,
          child: _isLoading
              ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: ctaFg, strokeWidth: 2))
              : const Text('Send Code', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ];
    }

    // Email Step 1: Verify & Reset
    return [
      TextButton(
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          foregroundColor: mutedColor,
        ),
        onPressed: () => setState(() => _emailStep = 0),
        child: const Text('Back', style: TextStyle(fontSize: 12.5)),
      ),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: ctaBg,
          foregroundColor: ctaFg,
          elevation: 0,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: _isLoading ? null : _handleEmailResetSubmit,
        child: _isLoading
            ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: ctaFg, strokeWidth: 2))
            : const Text('Reset Password', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ),
    ];
  }

  Future<void> _handleCnicResetSubmit() async {
    if (!_cnicFormKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final emis = _emisCtrl.text.trim();
    final cnic = _cnicCtrl.text.trim();
    final currentPin = _currentPinCtrl.text.trim();
    final newPass = _cnicNewPassCtrl.text;

    final ok = await widget.controller.resetPasswordOffline(
      schoolCode: emis.isNotEmpty ? emis : null,
      identifier: cnic,
      currentPin: currentPin,
      newPassword: newPass,
    );

    setState(() => _isLoading = false);

    if (ok) {
      setState(() {
        _emailStep = 2; // Show success view
      });
    }
  }

  Future<void> _handleRequestCode() async {
    if (!_emailStep1FormKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final email = _emailCtrl.text.trim();
    // Multi-tenant check
    final schools = await widget.controller.findSchoolsForIdentifier(email);
    if (schools.length > 1 && _emisCtrl.text.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _matchingSchools = schools;
        _selectedSchool = schools.first;
        _emisCtrl.text = schools.first.schoolCode;
      });
      return;
    }

    try {
      final res = await widget.controller.requestPasswordResetOtp(email);
      final msg = res['message'] as String? ?? 'A 6-digit verification code has been dispatched to $email.';

      Get.snackbar(
        'Code Dispatched',
        msg,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFEFF6FF),
        colorText: const Color(0xFF1E40AF),
        duration: const Duration(seconds: 5),
      );
    } catch (e) {
      Get.snackbar(
        'Notice',
        e.toString().replaceAll('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }

    setState(() {
      _isLoading = false;
      _emailStep = 1;
      _otpCtrl.clear();
    });
    _startResendTimer();
  }

  Future<void> _handleResendOtp() async {
    final email = _emailCtrl.text.trim();
    _startResendTimer();
    try {
      final res = await widget.controller.requestPasswordResetOtp(email);
      final msg = res['message'] as String? ?? 'A fresh 6-digit verification code has been dispatched to $email.';

      Get.snackbar(
        'Code Sent',
        msg,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFEFF6FF),
        colorText: const Color(0xFF1E40AF),
        duration: const Duration(seconds: 5),
      );
    } catch (e) {
      Get.snackbar(
        'Notice',
        e.toString().replaceAll('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _handleEmailResetSubmit() async {
    if (!_emailStep2FormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final school = _emisCtrl.text.trim().isNotEmpty ? _emisCtrl.text.trim() : null;
    final email = _emailCtrl.text.trim();
    final newPass = _newPassCtrl.text;
    final otp = _otpCtrl.text.trim();

    final ok = await widget.controller.resetPassword(
      schoolCode: school,
      identifier: email,
      newPassword: newPass,
      otp: otp,
    );

    setState(() => _isLoading = false);

    if (ok) {
      _resendTimer?.cancel();
      setState(() => _emailStep = 2);
    }
  }
}
