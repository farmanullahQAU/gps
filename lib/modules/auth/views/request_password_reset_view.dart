import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/one_ui_toast.dart';

/// Samsung One UI inspired Staff Password Reset Request screen.
/// Staff enters only their 13-digit CNIC and submits a request to the Head Teacher (Admin),
/// who receives an Admin-only notification and can directly set a new password.
class RequestPasswordResetView extends StatefulWidget {
  final String? initialCnic;

  const RequestPasswordResetView({super.key, this.initialCnic});

  @override
  State<RequestPasswordResetView> createState() => _RequestPasswordResetViewState();
}

class _RequestPasswordResetViewState extends State<RequestPasswordResetView> {
  final TextEditingController _cnicCtrl = TextEditingController();
  bool _isSubmitting = false;
  bool _isSubmitted = false;
  String? _submittedMessage;

  @override
  void initState() {
    super.initState();
    final raw = (widget.initialCnic ?? '').trim();
    if (RegExp(r'^[\d\-]{5,15}$').hasMatch(raw)) {
      _cnicCtrl.text = raw;
    }
  }

  @override
  void dispose() {
    _cnicCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitRequest() async {
    final digits = _cnicCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 13) {
      OneUiToast.show(
        'Please enter a valid 13-digit CNIC number.',
        title: 'Invalid CNIC',
        type: OneUiToastType.warning,
      );
      return;
    }

    setState(() => _isSubmitting = true);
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
          _isSubmitted = true;
          _submittedMessage = body['message']?.toString() ??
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
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: _isSubmitted
                    ? Column(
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
                              child: const Icon(
                                Icons.mark_email_read_rounded,
                                size: 30,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Request Sent to Head Teacher',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: headline,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _submittedMessage ??
                                'Your Head Teacher (Admin) has been notified and can now set a new password for your account.',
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
                      )
                    : Column(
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
                                      'Head Teacher (Admin) approval required',
                                      style: TextStyle(fontSize: 12, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Enter your 13-digit CNIC number. A password reset request will be sent directly to your Head Teacher (Admin) so they can set a new password for you.',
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
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: headline,
                            ),
                            decoration: InputDecoration(
                              hintText: '17301-1234567-1',
                              hintStyle: TextStyle(fontSize: 14, color: muted.withValues(alpha: 0.65)),
                              prefixIcon: Icon(Icons.badge_outlined, size: 20, color: muted),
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
                              onPressed: _isSubmitting ? null : _submitRequest,
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                  : const Icon(Icons.send_rounded, size: 18),
                              label: Text(
                                _isSubmitting ? 'Sending Request...' : 'Send Request to Admin',
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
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
    );
  }
}
