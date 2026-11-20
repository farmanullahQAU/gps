import 'package:flutter/material.dart';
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

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F5132), Color(0xFF064E3B), Color(0xFF022C22)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Clean Header Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified_user_rounded, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Account Verification',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 15),
                      label: const Text('Sign Out', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      onPressed: () async {
                        await authCtrl.logout();
                        Get.offAll(() => const LoginView());
                      },
                    ),
                  ],
                ),
              ),

              // Main Content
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

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Hero Emblem
                            Column(
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.28),
                                      width: 1.8,
                                    ),
                                  ),
                                  child: Icon(
                                    !isEmailVerified
                                        ? Icons.mark_email_unread_rounded
                                        : Icons.hourglass_top_rounded,
                                    size: 32,
                                    color: !isEmailVerified
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFF4ADE80),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  !isEmailVerified
                                      ? 'Verify Your Email'
                                      : (isAdmin ? 'Pending School Approval' : 'School Not Verified'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  !isEmailVerified
                                      ? 'Confirm your email to continue'
                                      : (isAdmin
                                          ? 'Awaiting administrator verification'
                                          : 'Features unlock once your school is verified'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 22),

                            // Step 1: Email Verification Card
                            _buildCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _stepBadge('1', done: isEmailVerified),
                                      const SizedBox(width: 10),
                                      const Expanded(
                                        child: Text(
                                          'Email Verification',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      _statusPill(
                                        isEmailVerified ? 'VERIFIED' : 'REQUIRED',
                                        isEmailVerified
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFFD97706),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: const Color(0xFFE2E8F0)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.email_outlined, size: 16, color: AppColors.primaryDark),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            email.isNotEmpty ? email : 'No email linked',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: email.isNotEmpty
                                                  ? AppColors.textPrimary
                                                  : const Color(0xFFEF4444),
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
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 10,
                                          color: AppColors.textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: '6-Digit Code',
                                          hintText: '••••••',
                                          counterText: '',
                                          filled: true,
                                          fillColor: const Color(0xFFF8FAFC),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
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
                                                foregroundColor: AppColors.textSecondary,
                                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                padding: const EdgeInsets.symmetric(vertical: 12),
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
                                                backgroundColor: AppColors.primaryDark,
                                                foregroundColor: Colors.white,
                                                elevation: 0,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                padding: const EdgeInsets.symmetric(vertical: 12),
                                              ),
                                              icon: _verifyingOtp
                                                  ? const SizedBox(
                                                      width: 15,
                                                      height: 15,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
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
                                        height: 46,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primaryDark,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                          icon: _sendingOtp
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Icon(Icons.send_rounded, size: 16),
                                          label: Text(
                                            _sendingOtp ? 'Sending Code...' : 'Send Verification Code',
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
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
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        _stepBadge('2', done: false, amber: true),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Text(
                                            'School Approval',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        _statusPill('PENDING', const Color(0xFFB45309)),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: const Color(0xFFFDE68A)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.school_rounded, size: 17, color: Color(0xFFB45309)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              schoolCode.isNotEmpty
                                                  ? '$schoolName • $schoolCode'
                                                  : schoolName,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF92400E),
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
                                          ? 'Under review. Access unlocks automatically once approved.'
                                          : 'Contact your Head Teacher for school verification.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 42,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFFB45309),
                                          side: const BorderSide(color: Color(0xFFF59E0B)),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: _checkingStatus
                                            ? const SizedBox(
                                                width: 15,
                                                height: 15,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Color(0xFFB45309),
                                                ),
                                              )
                                            : const Icon(Icons.refresh_rounded, size: 17),
                                        label: Text(
                                          _checkingStatus ? 'Checking...' : 'Check Status',
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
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

  Widget _buildCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _stepBadge(String num, {required bool done, bool amber = false}) {
    final bg = done
        ? const Color(0xFF16A34A)
        : (amber ? const Color(0xFFD97706) : AppColors.primaryDark);
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Center(
        child: done
            ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
            : Text(
                num,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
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
