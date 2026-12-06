import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/subscription_renewal_banner.dart';
import '../saas_controller.dart';

class SchoolSubscriptionView extends StatefulWidget {
  const SchoolSubscriptionView({super.key});

  @override
  State<SchoolSubscriptionView> createState() => _SchoolSubscriptionViewState();
}

class _SchoolSubscriptionViewState extends State<SchoolSubscriptionView> {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SaasController>();
    final canvas = AppTheme.canvas(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        title: Text(
          'Subscription & Plan',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: headline),
        ),
        backgroundColor: canvas,
        foregroundColor: headline,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              controller.loadSubscription();
              setState(() {});
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.tenantSubscription.value == null) {
          return Center(child: CircularProgressIndicator(color: brand));
        }

        final tenant = controller.tenantSubscription.value;
        if (tenant == null) {
          return Center(
            child: Text('Subscription details unavailable', style: TextStyle(color: muted)),
          );
        }

        return RefreshIndicator(
          color: brand,
          onRefresh: () async {
            await controller.loadSubscription();
            if (mounted) setState(() {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // 1. Current Plan & Renewal Card
              _buildSubscriptionHeroCard(context, tenant),

              // 4. Debug-Only Subscription Test Lab (never shown in release APKs)
              if (kDebugMode) ...[
                const SizedBox(height: 18),
                _sectionHeader(context, 'SUBSCRIPTION TEST LAB (DEBUG ONLY)'),
                const SizedBox(height: 8),
                _buildDebugTestLabCard(context, tenant.code.toString()),
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _sectionHeader(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: AppTheme.muted(context),
        ),
      ),
    );
  }

  Widget _buildSubscriptionHeroCard(BuildContext context, dynamic tenant) {
    final sub = SubscriptionService.instance;
    final status = sub.status;
    final days = sub.daysRemaining;
    final expiryStr = DateFormat('d MMM yyyy').format(sub.expiresAtDate);
    final isDark = AppTheme.isDark(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    final String planBadge = switch (tenant.subscriptionPlan) {
      'pro' => 'PRO PLAN',
      'enterprise' => 'ENTERPRISE',
      _ => 'STANDARD PLAN',
    };

    final Color statusColor;
    final String statusLabel;
    final String detailText;

    switch (status) {
      case SubscriptionStatus.active:
        statusColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
        statusLabel = 'ACTIVE';
        detailText = '$days day${days == 1 ? '' : 's'} remaining';
        break;
      case SubscriptionStatus.expiringSoon:
        statusColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
        statusLabel = 'RENEWING SOON';
        detailText = 'Renews in $days day${days == 1 ? '' : 's'}';
        break;
      case SubscriptionStatus.gracePeriod:
        statusColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
        statusLabel = 'GRACE PERIOD';
        final graceLeft = (7 + days).clamp(0, 7);
        detailText = '$graceLeft grace day${graceLeft == 1 ? '' : 's'} left';
        break;
      case SubscriptionStatus.expired:
        statusColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
        statusLabel = 'EXPIRED';
        detailText = 'Renew to restore cloud sync';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bentoBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: bentoBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.brandSoftBg(context),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  planBadge,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: brand, letterSpacing: 0.5),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusColor, letterSpacing: 0.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tenant.name.toString(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
          ),
          const SizedBox(height: 2),
          Text(
            'Code: ${tenant.code}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
          ),
          Divider(height: 24, color: bentoBorder),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Next Renewal Date', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted)),
                    const SizedBox(height: 2),
                    Text(expiryStr, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: headline)),
                    const SizedBox(height: 1),
                    Text(detailText, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: statusColor)),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryCtaBg(context),
                  foregroundColor: AppTheme.primaryCtaFg(context),
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                ),
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: const Text('Renew', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                onPressed: () => showRenewalDialog(
                  context,
                  schoolName: tenant.name.toString(),
                  emisCode: tenant.code.toString(),
                  onActivated: () {
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuotaCard({
    required BuildContext context,
    required String title,
    required int current,
    required int max,
    required IconData icon,
    required Color color,
  }) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final double percent = max > 0 ? (current / max).clamp(0.0, 1.0) : 0.0;
    final bool isNearLimit = percent >= 0.85;
    final barColor = isNearLimit ? AppColors.absent : color;
    final maxLabel = max >= 9999 ? 'Unlimited' : '$max';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bentoBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bentoBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: headline)),
                    const SizedBox(height: 2),
                    Text(
                      '$current / $maxLabel used',
                      style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Text(
                '${(percent * 100).round()}%',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: barColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 6,
              backgroundColor: barColor.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(
    BuildContext context,
    SaasController controller,
    dynamic plan,
    bool isCurrent,
  ) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bentoBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent ? brand : bentoBorder,
          width: isCurrent ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name.toString(),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: headline),
                ),
              ),
              if (isCurrent)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppTheme.brandSoftBg(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'CURRENT',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: brand),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                plan.pricePkr == 0 ? 'Free' : 'PKR ${plan.pricePkr}',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: brand),
              ),
              if (plan.pricePkr > 0)
                Text(
                  ' / ${plan.interval}',
                  style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(plan.description.toString(), style: TextStyle(fontSize: 11.5, color: muted)),
          if (!isCurrent) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: brand,
                  side: BorderSide(color: brand.withValues(alpha: 0.45)),
                  shape: const StadiumBorder(),
                ),
                onPressed: controller.isUpgrading.value
                    ? null
                    : () => controller.upgradePlan(plan.id),
                child: Text(
                  'Select ${plan.name}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDebugTestLabCard(BuildContext context, String emisCode) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final muted = AppTheme.muted(context);

    Widget simBtn(String label, SubscriptionStatus target, Color color) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        onPressed: () async {
          await SubscriptionService.instance.debugSimulateState(target);
          if (mounted) setState(() {});
          Get.snackbar(
            'Simulated: $label',
            'Status is now ${SubscriptionService.instance.status.name} (${SubscriptionService.instance.daysRemaining}d).',
            snackPosition: SnackPosition.BOTTOM,
          );
        },
        child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bentoBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bentoBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tap any state to preview banners & lock behavior, or generate a valid offline activation code for this school:',
            style: TextStyle(fontSize: 11.5, color: muted, height: 1.35),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              simBtn('Active (180d)', SubscriptionStatus.active, const Color(0xFF059669)),
              simBtn('Expiring (5d)', SubscriptionStatus.expiringSoon, const Color(0xFFD97706)),
              simBtn('Grace (-3d)', SubscriptionStatus.gracePeriod, const Color(0xFFDC2626)),
              simBtn('Expired (-10d)', SubscriptionStatus.expired, const Color(0xFF991B1B)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () async {
                final code = SubscriptionService.instance.debugGenerateOfflineCode(
                  emisCode: emisCode,
                );
                await Clipboard.setData(ClipboardData(text: code));
                Get.snackbar(
                  'Test Code Copied',
                  'Code: $code (valid for EMIS $emisCode, +180 days). Tap Renew to test activation.',
                  snackPosition: SnackPosition.BOTTOM,
                  duration: const Duration(seconds: 5),
                );
              },
              icon: const Icon(Icons.vpn_key_rounded, size: 17),
              label: const Text(
                'Generate & Copy Test Offline Code',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
