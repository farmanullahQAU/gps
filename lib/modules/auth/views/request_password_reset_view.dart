import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/one_ui_toast.dart';
import '../auth_controller.dart';

/// Samsung One UI inspired Password Reset screen supporting two clean methods:
/// 1. Via Admin (CNIC): Staff enters only their 13-digit CNIC and notifies Head Teacher (Admin).
/// 2. Via Email: Users with a verified email can self-reset using a 6-digit OTP code.
class RequestPasswordResetView extends StatefulWidget {
  final String? initialCnic;

  const RequestPasswordResetView({super.key, this.initialCnic});

  @override
  State<RequestPasswordResetView> createState() => _RequestPasswordResetViewState();
}

class _RequestPasswordResetViewState extends State<RequestPasswordResetView> {
  final AuthController _authCtrl = Get.find<AuthController>();

  // 0 = Request Admin (CNIC), 1 = Reset via Email
  int _activeTab = 0;

  // CNIC tab state
  final TextEditingController _cnicCtrl = TextEditingController();
  bool _isSubmittingCnic = false;
  bool _isCnicSubmitted = false;
  String? _cnicSubmittedMessage;

  // Email OTP tab state
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _newPwdCtrl = TextEditingController();
  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isResettingEmail = false;
  bool _obscureNewPwd = true;
  bool _isEmailResetDone = false;

  @override
  void initState() {
    super.initState();
    final raw = (widget.initialCnic ?? '').trim();
    if (raw.contains('@')) {
      _emailCtrl.text = raw;
      _activeTab = 1;
    } else if (RegExp(r'^[\d\-]{5,15}$').hasMatch(raw)) {
      _cnicCtrl.text = raw;
    }
  }

  @override
  void dispose() {
    _cnicCtrl.dispose();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitCnicRequest() async {
    final digits = _cnicCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 13) {
      OneUiToast.show(
        'Please enter a valid 13-digit CNIC number.',
        title: 'Invalid CNIC',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isSubmittingCnic = true);
    try {
      final uri = Uri.parse('https://api.maktabflow.com/api/v1/auth/request-password-reset');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'cnic': digits}),
          )
          .timeout(const Duration(seconds: 15));

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        if (!mounted) return;
        setState(() {
          _isCnicSubmitted = true;
          _cnicSubmittedMessage = body['message']?.toString() ??
              'Your password reset request has been sent to the Head Teacher (Admin).';
        });
        OneUiToast.show(
          'Head Teacher (Admin) has been notified.',
          title: 'Request Sent',
          type: OneUiToastType.success,
        );
      } else {
        OneUiToast.show(
          body['error']?.toString() ?? 'Could not submit request. Please check your CNIC.',
          title: 'Request Failed',
          type: OneUiToastType.error,
        );
      }
    } catch (_) {
      OneUiToast.show(
        'Please check your internet connection and try again.',
        title: 'Network Error',
        type: OneUiToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmittingCnic = false);
    }
  }

  Future<void> _sendEmailOtp() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (!email.contains('@') || !email.contains('.')) {
      OneUiToast.show(
        'Please enter a valid email address.',
        title: 'Invalid Email',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isSendingOtp = true);
    try {
      final res = await _authCtrl.requestPasswordResetOtp(email);
      if (res['success'] == true) {
        if (!mounted) return;
        setState(() => _otpSent = true);
        OneUiToast.show(
          'A 6-digit verification code was sent to $email.',
          title: 'Code Sent',
          type: OneUiToastType.success,
        );
      } else {
        OneUiToast.show(
          res['error']?.toString() ?? 'Could not send reset code to this email.',
          title: 'Failed',
          type: OneUiToastType.error,
        );
      }
    } catch (_) {
      OneUiToast.show(
        'Please check your internet connection and try again.',
        title: 'Network Error',
        type: OneUiToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isSendingOtp = false);
    }
  }

  Future<void> _submitEmailReset() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    final otp = _otpCtrl.text.trim();
    final newPwd = _newPwdCtrl.text.trim();

    if (otp.length != 6) {
      OneUiToast.show(
        'Please enter the 6-digit code sent to your email.',
        title: 'Code Required',
        type: OneUiToastType.warning,
      );
      return;
    }
    if (newPwd.length < 6) {
      OneUiToast.show(
        'New password must be at least 6 characters.',
        title: 'Weak Password',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isResettingEmail = true);
    try {
      final ok = await _authCtrl.resetPassword(
        identifier: email,
        newPassword: newPwd,
        otp: otp,
      );
      if (ok && mounted) {
        setState(() => _isEmailResetDone = true);
        OneUiToast.show(
          'Your password has been updated. You can sign in now.',
          title: 'Password Updated',
          type: OneUiToastType.success,
        );
      }
    } finally {
      if (mounted) setState(() => _isResettingEmail = false);
    }
  }

  InputDecoration _oneUiInput(
    BuildContext context, {
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final canvas = AppTheme.canvas(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13.5, color: muted.withValues(alpha: 0.65)),
      prefixIcon: Icon(prefixIcon, size: 20, color: muted),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: canvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: brand, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    final isDone = (_activeTab == 0 && _isCnicSubmitted) || (_activeTab == 1 && _isEmailResetDone);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        backgroundColor: canvas,
        foregroundColor: headline,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Reset Password',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.35,
            color: headline,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Samsung One UI 2-Tab Segmented Pill Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _tabPill(
                            label: 'Via Admin (CNIC)',
                            icon: Icons.badge_outlined,
                            selected: _activeTab == 0,
                            brand: brand,
                            muted: muted,
                            onTap: () => setState(() => _activeTab = 0),
                          ),
                        ),
                        Expanded(
                          child: _tabPill(
                            label: 'Via Email',
                            icon: Icons.email_outlined,
                            selected: _activeTab == 1,
                            brand: brand,
                            muted: muted,
                            onTap: () => setState(() => _activeTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Main Samsung One UI 24px Borderless Squircle Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: isDone
                        ? _buildSuccessState(headline, muted, brand)
                        : (_activeTab == 0
                            ? _buildCnicTab(context, headline, muted, brand)
                            : _buildEmailTab(context, headline, muted, brand)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabPill({
    required String label,
    required IconData icon,
    required bool selected,
    required Color brand,
    required Color muted,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? brand : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: selected ? Colors.white : muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessState(Color headline, Color muted, Color brand) {
    final isEmail = _activeTab == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isEmail ? Icons.check_circle_rounded : Icons.mark_email_read_rounded,
              size: 30,
              color: const Color(0xFF16A34A),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          isEmail ? 'Password Updated' : 'Request Sent to Head Teacher',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
        ),
        const SizedBox(height: 8),
        Text(
          isEmail
              ? 'Your password has been reset successfully. You can now sign in with your new password.'
              : (_cnicSubmittedMessage ??
                  'Your Head Teacher (Admin) has been notified and can now set a new password for your account.'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.45, color: muted),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            onPressed: () => Get.back(),
            child: const Text(
              'Back to Sign In',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCnicTab(BuildContext context, Color headline, Color muted, Color brand) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.brandSoftBg(context),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.lock_reset_rounded, size: 24, color: brand),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Request Password Reset',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: headline,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Head Teacher (Admin) will set your new password',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Enter your 13-digit CNIC number. Only your Head Teacher (Admin) will be notified so they can directly reset your password.',
          style: TextStyle(fontSize: 13, height: 1.45, color: muted),
        ),
        const SizedBox(height: 18),
        Text(
          'Staff CNIC Number',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _cnicCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9\-]')),
            LengthLimitingTextInputFormatter(15),
          ],
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: headline),
          decoration: _oneUiInput(
            context,
            hint: '17301-1234567-1',
            prefixIcon: Icons.badge_outlined,
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            onPressed: _isSubmittingCnic ? null : _submitCnicRequest,
            icon: _isSubmittingCnic
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(
              _isSubmittingCnic ? 'Sending Request...' : 'Send Request to Admin',
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmailTab(BuildContext context, Color headline, Color muted, Color brand) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.brandSoftBg(context),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.mark_email_unread_rounded, size: 22, color: brand),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reset via Email',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: headline,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Self-service reset with 6-digit email code',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Registered Email Address',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: headline),
          decoration: _oneUiInput(
            context,
            hint: 'teacher@kpese.gov.pk',
            prefixIcon: Icons.email_outlined,
          ),
        ),
        if (!_otpSent) ...[
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: brand,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              onPressed: _isSendingOtp ? null : _sendEmailOtp,
              icon: _isSendingOtp
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _isSendingOtp ? 'Sending Code...' : 'Send Verification Code',
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
          Text(
            '6-Digit Verification Code',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 4, color: headline),
            decoration: _oneUiInput(
              context,
              hint: '000000',
              prefixIcon: Icons.pin_outlined,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'New Password',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _newPwdCtrl,
            obscureText: _obscureNewPwd,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: headline),
            decoration: _oneUiInput(
              context,
              hint: 'Minimum 6 characters',
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureNewPwd ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () => setState(() => _obscureNewPwd = !_obscureNewPwd),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: brand,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              onPressed: _isResettingEmail ? null : _submitEmailReset,
              icon: _isResettingEmail
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded, size: 20),
              label: Text(
                _isResettingEmail ? 'Updating Password...' : 'Reset Password',
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
