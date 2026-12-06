import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/admin_controller.dart';
import '../auth_controller.dart';
import 'login_view.dart';

/// Dedicated Account & School Verification Gate.
/// - Enforces Email OTP verification for all users (Staff & Head Teachers).
/// - Displays School Approval status when the school is awaiting verification.
class VerificationGateView extends StatefulWidget {
  const VerificationGateView({super.key});

  @override
  State<VerificationGateView> createState() => _VerificationGateViewState();
}

class _VerificationGateViewState extends State<VerificationGateView> {
  final TextEditingController _otpCtrl = TextEditingController();
  bool _sendingOtp = false;
  bool _verifyingOtp = false;
  bool _otpSent = false;
  bool _checkingStatus = false;
  String? _cachedSchoolName;
  String? _cachedSchoolCode;

  @override
  void initState() {
    super.initState();
    _loadSchoolMeta();
  }

  Future<void> _loadSchoolMeta() async {
    final authCtrl = Get.find<AuthController>();
    final schoolMap = await authCtrl.authRepository.getCachedSchool();
    if (!mounted || schoolMap == null) return;
    setState(() {
      _cachedSchoolName = schoolMap['name']?.toString();
      _cachedSchoolCode = schoolMap['code']?.toString();
    });
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp(AuthController authCtrl) async {
    setState(() => _sendingOtp = true);
    try {
      final res = await authCtrl.sendVerificationEmail();
      if (!mounted) return;
      if (res['ok'] == true || res['success'] == true) {
        setState(() => _otpSent = true);
      }
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _verifyOtp(AuthController authCtrl) async {
    final code = _otpCtrl.text.trim();
    if (code.length < 6) {
      Get.snackbar('Invalid Code', 'Enter the 6-digit verification code.');
      return;
    }
    setState(() => _verifyingOtp = true);
    try {
      await authCtrl.verifyEmailWithOtp(code);
    } finally {
      if (mounted) setState(() => _verifyingOtp = false);
    }
  }

  Future<void> _refreshStatus(AuthController authCtrl) async {
    setState(() => _checkingStatus = true);
    try {
      await authCtrl.refreshVerificationStatus();
      await _loadSchoolMeta();
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    final themeCtrl = Get.find<ThemeController>();
    final isDark = AppTheme.isDark(context);
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);
    final brandSoft = AppTheme.brandSoftBg(context);
    final successColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final amberColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: bentoBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: bentoBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_user_rounded, color: brand, size: 15),
                          const SizedBox(width: 6),
                          Text(
                            'Account Verification',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: headline,
                            ),
                          ),
                        ],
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
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () async {
                        await authCtrl.logout();
                        Get.offAll(() => const LoginView());
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: bentoBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: bentoBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.logout_rounded, size: 14, color: muted),
                            const SizedBox(width: 5),
                            Text(
                              'Sign Out',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: headline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Main Scrollable Content
              Expanded(
                child: Obx(() {
                  final user = authCtrl.currentUser.value;
                  final isEmailVerified = authCtrl.isEmailVerified;
                  final isSchoolPending = authCtrl.isSchoolPendingVerification.value;
                  final isAdmin = user?.isAdmin ?? false;
                  final email = (user?.email ?? '').trim();
                  final adminSchool = Get.isRegistered<AdminController>()
                      ? Get.find<AdminController>().school.value
                      : null;
                  final schoolName = (adminSchool?.name.isNotEmpty == true)
                      ? adminSchool!.name
                      : (_cachedSchoolName?.isNotEmpty == true ? _cachedSchoolName! : 'Your School');
                  final schoolCode = (adminSchool?.code.isNotEmpty == true)
                      ? adminSchool!.code
                      : (_cachedSchoolCode ?? '');

                  final heroAccent = !isEmailVerified ? brand : amberColor;

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Hero Emblem & Title
                            Column(
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: !isEmailVerified
                                        ? brandSoft
                                        : amberColor.withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: heroAccent.withValues(alpha: 0.28),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    !isEmailVerified
                                        ? Icons.mark_email_unread_rounded
                                        : Icons.hourglass_top_rounded,
                                    size: 30,
                                    color: heroAccent,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  !isEmailVerified
                                      ? 'Verify Your Email'
                                      : (isAdmin ? 'School Under Review' : 'School Pending Verification'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: headline,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  !isEmailVerified
                                      ? 'Confirm your official email address to secure your workspace and unlock full access.'
                                      : (isAdmin
                                          ? 'Your email is verified. Your school registration is awaiting administrator approval.'
                                          : 'Your workspace will unlock automatically once your school is verified.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: muted,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 22),

                            // Step 1: Email Verification Card
                            _buildCard(
                              context: context,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _stepBadge(context, '01', done: isEmailVerified),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Email Verification',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: headline,
                                          ),
                                        ),
                                      ),
                                      _statusPill(
                                        isEmailVerified ? 'VERIFIED' : 'REQUIRED',
                                        isEmailVerified ? successColor : amberColor,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                    decoration: BoxDecoration(
                                      color: canvas,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: bentoBorder),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.email_outlined, size: 16, color: brand),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            email.isNotEmpty ? email : 'No email linked',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: email.isNotEmpty
                                                  ? headline
                                                  : Theme.of(context).colorScheme.error,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isEmailVerified) ...[
                                    const SizedBox(height: 14),
                                    if (_otpSent) ...[
                                      TextField(
                                        controller: _otpCtrl,
                                        keyboardType: TextInputType.number,
                                        maxLength: 6,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 10,
                                          color: headline,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: '6-Digit Verification Code',
                                          labelStyle: TextStyle(color: muted, fontSize: 12.5),
                                          hintText: '••••••',
                                          hintStyle: TextStyle(color: muted.withValues(alpha: 0.5)),
                                          counterText: '',
                                          filled: true,
                                          fillColor: canvas,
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
                                            borderSide: BorderSide(color: brand, width: 1.5),
                                          ),
                                          isDense: true,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: headline,
                                                side: BorderSide(color: bentoBorder),
                                                shape: const StadiumBorder(),
                                                padding: const EdgeInsets.symmetric(vertical: 13),
                                              ),
                                              onPressed: _sendingOtp ? null : () => _sendOtp(authCtrl),
                                              child: Text(
                                                _sendingOtp ? 'Sending...' : 'Resend',
                                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            flex: 2,
                                            child: ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppTheme.primaryCtaBg(context),
                                                foregroundColor: AppTheme.primaryCtaFg(context),
                                                elevation: 0,
                                                shape: const StadiumBorder(),
                                                padding: const EdgeInsets.symmetric(vertical: 13),
                                              ),
                                              icon: _verifyingOtp
                                                  ? SizedBox(
                                                      width: 15,
                                                      height: 15,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: AppTheme.primaryCtaFg(context),
                                                      ),
                                                    )
                                                  : const Icon(Icons.check_rounded, size: 18),
                                              onPressed: _verifyingOtp ? null : () => _verifyOtp(authCtrl),
                                              label: Text(
                                                _verifyingOtp ? 'Verifying...' : 'Verify Email',
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ] else
                                      SizedBox(
                                        width: double.infinity,
                                        height: 48,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.primaryCtaBg(context),
                                            foregroundColor: AppTheme.primaryCtaFg(context),
                                            elevation: 0,
                                            shape: const StadiumBorder(),
                                          ),
                                          icon: _sendingOtp
                                              ? SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: AppTheme.primaryCtaFg(context),
                                                  ),
                                                )
                                              : const Icon(Icons.send_rounded, size: 16),
                                          label: Text(
                                            _sendingOtp ? 'Sending Code...' : 'Send Verification Code',
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                          ),
                                          onPressed: (_sendingOtp || email.isEmpty)
                                              ? null
                                              : () => _sendOtp(authCtrl),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),

                            // Step 2: School Verification Card (if school is pending)
                            if (isSchoolPending) ...[
                              const SizedBox(height: 14),
                              _buildCard(
                                context: context,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        _stepBadge(context, '02', done: false, amber: true),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'School Approval',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: headline,
                                            ),
                                          ),
                                        ),
                                        _statusPill('PENDING', amberColor),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: amberColor.withValues(alpha: isDark ? 0.12 : 0.08),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: amberColor.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.school_rounded, size: 17, color: amberColor),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              schoolCode.isNotEmpty
                                                  ? '$schoolName • $schoolCode'
                                                  : schoolName,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: headline,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      isAdmin
                                          ? 'Your registration is under review. Full access unlocks automatically once approved.'
                                          : 'Contact your Head Teacher for school verification.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: muted,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 46,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: brand,
                                          side: BorderSide(color: brand.withValues(alpha: 0.45)),
                                          shape: const StadiumBorder(),
                                        ),
                                        icon: _checkingStatus
                                            ? SizedBox(
                                                width: 15,
                                                height: 15,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: brand,
                                                ),
                                              )
                                            : const Icon(Icons.refresh_rounded, size: 17),
                                        label: Text(
                                          _checkingStatus ? 'Checking Status...' : 'Check Approval Status',
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                        ),
                                        onPressed: _checkingStatus
                                            ? null
                                            : () => _refreshStatus(authCtrl),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required BuildContext context, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.bentoBg(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.bentoBorder(context)),
      ),
      child: child,
    );
  }

  Widget _stepBadge(BuildContext context, String num, {required bool done, bool amber = false}) {
    final isDark = AppTheme.isDark(context);
    final successColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final amberColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final bg = done ? successColor : (amber ? amberColor : AppTheme.brand(context));
    final fg = isDark && (done || amber) ? Colors.black : Colors.white;

    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: done
            ? Icon(Icons.check_rounded, size: 15, color: fg)
            : Text(
                num,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
      ),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
