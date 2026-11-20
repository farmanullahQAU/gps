import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';

class SubscriptionRenewalBanner extends StatelessWidget {
  final String schoolName;
  final String emisCode;

  const SubscriptionRenewalBanner({
    super.key,
    required this.schoolName,
    required this.emisCode,
  });

  @override
  Widget build(BuildContext context) {
    final sub = SubscriptionService.instance;
    final status = sub.status;
    if (status == SubscriptionStatus.active) return const SizedBox.shrink();

    final isGrace = status == SubscriptionStatus.gracePeriod;
    final days = sub.daysRemaining;
    final bgColor = isGrace ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB);
    final borderColor = isGrace ? const Color(0xFFFCA5A5) : const Color(0xFFFDE68A);
    final accentColor = isGrace ? const Color(0xFFDC2626) : const Color(0xFFD97706);

    final message = isGrace
        ? 'Subscription expired. Grace period ends in ${7 + days} day(s).'
        : '6-month subscription renews in $days day(s).';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.workspace_premium_rounded, color: accentColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accentColor),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => showRenewalDialog(context, schoolName: schoolName, emisCode: emisCode),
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
}) {
  final codeCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.payments_outlined, color: AppColors.primaryDark),
          SizedBox(width: 8),
          Expanded(child: Text('6-Month Subscription Renewal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Transfer the 6-month renewal fee using any method below, then send your payment screenshot on WhatsApp for instant activation:',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            _paymentRow('JazzCash / Easypaisa', '0300-0000000'),
            const SizedBox(height: 6),
            _paymentRow('Bank Account (IBAN)', 'PK00 XXXX 0000 0000 0000'),
            const SizedBox(height: 6),
            _paymentRow('School / EMIS', '$schoolName ($emisCode)'),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Offline Activation Code (Optional)',
                hintText: 'YYYYMMDD-XXXXXXXX',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        TextButton(
          onPressed: () async {
            final ok = await SubscriptionService.instance.activateWithOfflineCode(
              emisCode: emisCode,
              code: codeCtrl.text,
            );
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Subscription activated successfully!')),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invalid activation code.')),
              );
            }
          },
          child: const Text('Activate Code'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.chat_rounded, size: 16),
          label: const Text('WhatsApp'),
          onPressed: () async {
            final msg = Uri.encodeComponent(
              'Assalam-o-Alaikum, I have sent the 6-month renewal payment for $schoolName (EMIS: $emisCode).',
            );
            final uri = Uri.parse('https://wa.me/923000000000?text=$msg');
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          },
        ),
      ],
    ),
  );
}

Widget _paymentRow(String label, String value) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
      ],
    ),
  );
}
