import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';

class SubscriptionRenewalBanner extends StatelessWidget {
  final String schoolName;
  final String emisCode;
  final VoidCallback? onActivated;

  const SubscriptionRenewalBanner({
    super.key,
    required this.schoolName,
    required this.emisCode,
    this.onActivated,
  });

  @override
  Widget build(BuildContext context) {
    final sub = SubscriptionService.instance;
    final status = sub.status;
    if (status == SubscriptionStatus.active) return const SizedBox.shrink();

    final isDark = AppTheme.isDark(context);
    final isUrgent = status == SubscriptionStatus.gracePeriod || status == SubscriptionStatus.expired;
    final days = sub.daysRemaining;
    final expiryStr = DateFormat('d MMM yyyy').format(sub.expiresAtDate);

    final bgColor = isUrgent
        ? (isDark ? const Color(0xFF3F1D1D) : const Color(0xFFFEF2F2))
        : (isDark ? const Color(0xFF3B2F14) : const Color(0xFFFFFBEB));
    final borderColor = isUrgent
        ? (isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5))
        : (isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A));
    final accentColor = isUrgent
        ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
        : (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706));

    final String message;
    if (status == SubscriptionStatus.expired) {
      message = 'Subscription expired on $expiryStr. Please renew to continue full cloud sync.';
    } else if (status == SubscriptionStatus.gracePeriod) {
      final graceLeft = (7 + days).clamp(0, 7);
      message = 'Subscription expired ($expiryStr). Grace period ends in $graceLeft day(s).';
    } else {
      message = 'Subscription renews on $expiryStr ($days day${days == 1 ? '' : 's'} left).';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.workspace_premium_rounded, color: accentColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accentColor, height: 1.3),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: isDark ? Colors.black : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => showRenewalDialog(
              context,
              schoolName: schoolName,
              emisCode: emisCode,
              onActivated: onActivated,
            ),
            child: const Text('Renew', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

void showRenewalDialog(
  BuildContext context, {
  required String schoolName,
  required String emisCode,
  VoidCallback? onActivated,
}) {
  final codeCtrl = TextEditingController();
  final canvas = AppTheme.canvas(context);
  final headline = AppTheme.headline(context);
  final muted = AppTheme.muted(context);
  final brand = AppTheme.brand(context);
  final sub = SubscriptionService.instance;
  final expiryStr = DateFormat('d MMM yyyy').format(sub.expiresAtDate);

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: canvas,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Icon(Icons.payments_outlined, color: brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '6-Month Subscription Renewal',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: headline),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current renewal date: $expiryStr. Enter your activation code below to renew $schoolName ($emisCode):',
              style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              style: TextStyle(color: headline, fontSize: 13.5, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Activation Code',
                labelStyle: TextStyle(color: muted, fontSize: 12.5),
                hintText: 'YYYYMMDD-XXXXXXXX',
                hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                isDense: true,
                filled: true,
                fillColor: AppTheme.bentoBg(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppTheme.bentoBorder(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppTheme.bentoBorder(context)),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Close', style: TextStyle(color: muted)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: brand,
            foregroundColor: Colors.white,
          ),
          onPressed: () async {
            final ok = await SubscriptionService.instance.activateWithOfflineCode(
              emisCode: emisCode,
              code: codeCtrl.text,
            );
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.pop(ctx);
              onActivated?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Subscription activated successfully!')),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invalid activation code.')),
              );
            }
          },
          child: const Text('Activate Code', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

Widget _paymentRow(BuildContext context, String label, String value) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: AppTheme.bentoBg(context),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppTheme.bentoBorder(context)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.muted(context))),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.headline(context))),
      ],
    ),
  );
}
