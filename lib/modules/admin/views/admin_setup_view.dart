import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/staff_avatar.dart';
import '../admin_controller.dart';
import 'register_teacher_view.dart';
import '../../settings/views/edit_profile_view.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import '../../../core/services/subscription_service.dart';
import '../../saas/views/school_subscription_view.dart';

/// Focused Head Teacher School Administration Hub:
/// Houses only core institutional governance & configuration items that are not
/// duplicated on the Home Dashboard or Utilities tab:
/// 1. School Profile & Bell Timings (via the top summary card or tile)
/// 2. Gazetted Holidays & Academic Calendar
/// 3. Correction Approvals & System Audit Trail
/// 4. Export All School Data (Full 14-Table Takeout)
class AdminSetupView extends StatelessWidget {
  const AdminSetupView({super.key});

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<AdminController>();
    final authCtrl = Get.find<AuthController>();

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'school_setup_title'.tr,
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppTheme.headline(context)),
        ),
        backgroundColor: AppTheme.surface(context),
        foregroundColor: AppTheme.headline(context),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Obx(() {
        final user = authCtrl.currentUser.value;
        final isAdmin = user?.isAdmin ?? false;

        // If a non-admin user navigates to this tab, show an executive restricted notice
        if (!isAdmin) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppTheme.isDark(context) ? const Color(0xFF78350F).withValues(alpha: 0.3) : const Color(0xFFFEF3C7),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFFBBF24), width: 1.5),
                    ),
                    child: const Icon(Icons.admin_panel_settings_outlined, size: 34, color: Color(0xFFB45309)),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Administrator Access Required',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.headline(context)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This section is reserved for the School Head Teacher and administrative in-charge. All daily teaching and attendance tools are available on your Home Dashboard.',
                    style: TextStyle(fontSize: 13, height: 1.5, color: AppTheme.muted(context)),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final sch = adminCtrl.school.value;
        final set = adminCtrl.settings.value;
        final holidaysCount = adminCtrl.holidays.length;
        final pendingCorrections = adminCtrl.correctionRequests
            .where((r) => r.status == 'pending')
            .length;
        final auditCount = adminCtrl.auditLogs.length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            // 1. Sleek Deep-Emerald School Identity & Timings Hero Card
            _SchoolOverviewCard(
              name: sch?.name ?? 'School Administration',
              emisCode: sch?.code ?? 'EMIS-PORTAL',
              schoolType: set?.schoolType ?? 'GPS',
              district: set?.district ?? 'Peshawar',
              tehsil: set?.tehsil ?? 'City Peshawar',
              circleOffice: set?.circleOffice ?? 'ASDEO Circle City-I',
              climateZone: set?.climateZone ?? 'summer_zone',
              openingTime: set?.openingTime ?? '08:00',
              closingTime: set?.closingTime ?? '13:30',
              cutoffTime: set?.lateCutoffTime ?? '08:15',
              headTeacher: set?.headTeacherName ?? (user?.name ?? 'Head Teacher'),
              onEdit: () => Get.to(() => const SchoolProfileSubPage()),
            ),
            const SizedBox(height: 14),

            // 2. Compact 3-Metric Governance Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppTheme.bentoBorder(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _adminStatCell('Holidays', '$holidaysCount', const Color(0xFFD97706), context),
                  ),
                  Container(width: 1, height: 24, color: AppTheme.bentoBorder(context)),
                  Expanded(
                    child: _adminStatCell(
                      'Pending',
                      '$pendingCorrections',
                      pendingCorrections > 0 ? const Color(0xFFDC2626) : const Color(0xFF0F766E),
                      context,
                    ),
                  ),
                  Container(width: 1, height: 24, color: AppTheme.bentoBorder(context)),
                  Expanded(
                    child: _adminStatCell('Audit Logs', '$auditCount', const Color(0xFF1D4ED8), context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 3. Clean, Minimal Governance & Data Group
            const _HubSectionTitle('GOVERNANCE & DATA'),
            const SizedBox(height: 8),
            Container(
              decoration: _groupCardDecoration(context),
              child: Column(
                children: [
                  _SettingsHubTile(
                    icon: Icons.event_note_rounded,
                    color: const Color(0xFFD97706),
                    title: 'Holidays & Calendar',
                    subtitle: 'Manage gazetted school holidays',
                    badgeText: '$holidaysCount',
                    onTap: () => Get.to(() => const HolidaysManagementSubPage()),
                  ),
                  Divider(height: 1, indent: 64, color: AppTheme.bentoBorder(context)),
                  _SettingsHubTile(
                    icon: Icons.verified_user_outlined,
                    color: const Color(0xFF0F766E),
                    title: 'Approvals & Audit Trail',
                    subtitle: 'Correction requests & activity logs',
                    badgeText: pendingCorrections > 0 ? '$pendingCorrections' : '$auditCount',
                    highlightBadge: pendingCorrections > 0,
                    onTap: () => Get.to(() => const ApprovalsAuditSubPage()),
                  ),
                  Divider(height: 1, indent: 64, color: AppTheme.bentoBorder(context)),
                  _SettingsHubTile(
                    icon: Icons.workspace_premium_rounded,
                    color: AppTheme.brand(context),
                    title: 'Subscription & Plan',
                    subtitle: 'View plan quotas, renewal date & activate code',
                    badgeText: '${SubscriptionService.instance.daysRemaining}d',
                    highlightBadge: SubscriptionService.instance.status != SubscriptionStatus.active,
                    onTap: () => Get.to(() => const SchoolSubscriptionView()),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _adminStatCell(String label, String value, Color color, BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted(context),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Hub Overview Card & Shared Widgets
// ---------------------------------------------------------------------------
class _SchoolOverviewCard extends StatelessWidget {
  final String name;
  final String emisCode;
  final String schoolType;
  final String district;
  final String tehsil;
  final String circleOffice;
  final String climateZone;
  final String openingTime;
  final String closingTime;
  final String cutoffTime;
  final String headTeacher;
  final VoidCallback onEdit;

  const _SchoolOverviewCard({
    required this.name,
    required this.emisCode,
    required this.schoolType,
    required this.district,
    required this.tehsil,
    required this.circleOffice,
    required this.climateZone,
    required this.openingTime,
    required this.closingTime,
    required this.cutoffTime,
    required this.headTeacher,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final isWinter = climateZone == 'winter_zone';
    final brand = AppTheme.brand(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryDark, brand],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: brand.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFACC15).withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$emisCode · $schoolType',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFDE047),
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isWinter ? 'Winter' : 'Summer',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: onEdit,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined, size: 13, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Edit',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$district · $tehsil · $circleOffice',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
          // Clean 3-Column Timing Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Expanded(child: _timeCell('Opens', openingTime)),
                Container(width: 1, height: 22, color: Colors.white.withValues(alpha: 0.15)),
                Expanded(child: _timeCell('Closes', closingTime)),
                Container(width: 1, height: 22, color: Colors.white.withValues(alpha: 0.15)),
                Expanded(child: _timeCell('Late Cutoff', cutoffTime)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeCell(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
      ],
    );
  }
}

class _HubSectionTitle extends StatelessWidget {
  final String text;
  const _HubSectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: AppTheme.muted(context),
        ),
      ),
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String badgeText;
  final bool highlightBadge;
  final VoidCallback onTap;

  const _SettingsHubTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.onTap,
    this.highlightBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.headline(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: highlightBadge
                    ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFEF3C7))
                    : color.withValues(alpha: isDark ? 0.18 : 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: highlightBadge
                      ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                      : color,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.muted(context)),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _groupCardDecoration([BuildContext? context]) {
  if (context != null) {
    return BoxDecoration(
      color: AppTheme.surface(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppTheme.bentoBorder(context)),
    );
  }
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: AppColors.border),
  );
}

// ===========================================================================
// SUB-PAGE 1: KPK School Profile & Bell Timings
// ===========================================================================
class SchoolProfileSubPage extends StatefulWidget {
  const SchoolProfileSubPage({super.key});

  @override
  State<SchoolProfileSubPage> createState() => _SchoolProfileSubPageState();
}

class _SchoolProfileSubPageState extends State<SchoolProfileSubPage> {
  final AdminController _controller = Get.find<AdminController>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _tehsilCtrl;
  late final TextEditingController _circleCtrl;
  late final TextEditingController _openCtrl;
  late final TextEditingController _closeCtrl;
  late final TextEditingController _cutoffCtrl;
  late final TextEditingController _htCtrl;
  late String _schoolType;
  late String _climateZone;

  @override
  void initState() {
    super.initState();
    final sch = _controller.school.value;
    final set = _controller.settings.value;

    _nameCtrl = TextEditingController(text: sch?.name ?? 'Govt Primary School Gulbahar No. 1 Peshawar');
    _codeCtrl = TextEditingController(text: sch?.code ?? 'EMIS-12405');
    _addressCtrl = TextEditingController(text: sch?.address ?? 'Gulbahar Colony, Peshawar, KPK');
    _phoneCtrl = TextEditingController(text: sch?.phone ?? '+92912214455');
    _districtCtrl = TextEditingController(text: set?.district ?? 'Peshawar');
    _tehsilCtrl = TextEditingController(text: set?.tehsil ?? 'City Peshawar');
    _circleCtrl = TextEditingController(text: set?.circleOffice ?? 'ASDEO Circle City-I');
    _openCtrl = TextEditingController(text: set?.openingTime ?? '08:00');
    _closeCtrl = TextEditingController(text: set?.closingTime ?? '13:30');
    _cutoffCtrl = TextEditingController(text: set?.lateCutoffTime ?? '08:15');
    _htCtrl = TextEditingController(text: set?.headTeacherName ?? 'Muhammad Yousaf Khan (HT)');
    _schoolType = set?.schoolType ?? 'GPS';
    _climateZone = set?.climateZone ?? 'summer_zone';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _districtCtrl.dispose();
    _tehsilCtrl.dispose();
    _circleCtrl.dispose();
    _openCtrl.dispose();
    _closeCtrl.dispose();
    _cutoffCtrl.dispose();
    _htCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime(TextEditingController target) async {
    final parts = target.text.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.firstOrNull ?? '8') ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() => target.text = '$hh:$mm');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.headline(context);
    final cardBg = AppTheme.surface(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'School Profile & Timings',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: textPrimary),
        ),
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                // 1. School Category Selector
                _formSectionCard(
                  title: 'School Category & Classification',
                  icon: Icons.category_outlined,
                  children: [
                    Row(
                      children: [
                        _categoryOption(
                          type: 'GPS',
                          title: 'GPS',
                          subtitle: 'Boys Primary',
                          icon: Icons.boy_rounded,
                          color: const Color(0xFF0284C7),
                        ),
                        const SizedBox(width: 8),
                        _categoryOption(
                          type: 'GGPS',
                          title: 'GGPS',
                          subtitle: 'Girls Primary',
                          icon: Icons.girl_rounded,
                          color: const Color(0xFFDB2777),
                        ),
                        const SizedBox(width: 8),
                        _categoryOption(
                          type: 'GCMPS',
                          title: 'GCMPS',
                          subtitle: 'Model Primary',
                          icon: Icons.stars_rounded,
                          color: const Color(0xFF0D9488),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Official KPK E&SED Identity
                _formSectionCard(
                  title: 'School Identity',
                  icon: Icons.school_outlined,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      decoration: const InputDecoration(
                        labelText: 'Official School Name',
                        hintText: 'e.g. Govt Primary School Gulbahar No. 1 Peshawar',
                        prefixIcon: Icon(Icons.account_balance_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _codeCtrl,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        labelText: 'KPK EMIS Code',
                        hintText: 'e.g. 12405',
                        prefixIcon: const Icon(Icons.tag_rounded, size: 20),
                        suffixIcon: Container(
                          margin: const EdgeInsets.all(8),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF166534)),
                              SizedBox(width: 4),
                              Text('Verified', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF166534))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3. Bell Timings & Late Arrival (Interactive Cards)
                _formSectionCard(
                  title: 'Bell Timings & Late Arrival Rules',
                  icon: Icons.schedule_rounded,
                  children: [
                    Row(
                      children: [
                        _timingCard(
                          title: 'Opening Bell',
                          timeText: _openCtrl.text,
                          icon: Icons.wb_sunny_outlined,
                          color: const Color(0xFF166534),
                          onTap: () => _pickTime(_openCtrl),
                        ),
                        const SizedBox(width: 8),
                        _timingCard(
                          title: 'Late Cutoff',
                          timeText: _cutoffCtrl.text,
                          icon: Icons.timer_outlined,
                          color: const Color(0xFFB45309),
                          onTap: () => _pickTime(_cutoffCtrl),
                        ),
                        const SizedBox(width: 8),
                        _timingCard(
                          title: 'Closing Bell',
                          timeText: _closeCtrl.text,
                          icon: Icons.nightlight_outlined,
                          color: const Color(0xFF475569),
                          onTap: () => _pickTime(_closeCtrl),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF92400E)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Students arriving after ${_cutoffCtrl.text} are marked as Late.',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF78350F)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 4. KPK Seasonal Climate Zone
                _formSectionCard(
                  title: 'Seasonal Climate Zone',
                  icon: Icons.thermostat_outlined,
                  children: [
                    Row(
                      children: [
                        _climateOption(
                          zoneKey: 'summer_zone',
                          title: 'Summer Zone',
                          desc: 'Malakand (Batkhela/Dargai), Lower Dir, Buner, Peshawar, Mardan, Swabi (Winter: Jan 1–15 • Summer: Jun 1–Aug 31)',
                          icon: Icons.wb_sunny_rounded,
                          color: const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 8),
                        _climateOption(
                          zoneKey: 'winter_zone',
                          title: 'Winter Zone',
                          desc: 'Swat, Upper Dir, Shangla, Chitral, Abbottabad, Mansehra (Winter: Dec 23–Feb 28 • Summer: Jul 1–31)',
                          icon: Icons.ac_unit_rounded,
                          color: const Color(0xFF0284C7),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 5. District & Circle Office Jurisdiction
                _formSectionCard(
                  title: 'District & Circle Office Jurisdiction',
                  icon: Icons.location_on_outlined,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _districtCtrl,
                            decoration: const InputDecoration(
                              labelText: 'District',
                              prefixIcon: Icon(Icons.location_city_outlined, size: 18),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _tehsilCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tehsil',
                              prefixIcon: Icon(Icons.place_outlined, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _circleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ASDEO / SDEO Circle Office',
                        hintText: 'e.g. ASDEO Circle City-I',
                        prefixIcon: Icon(Icons.apartment_rounded, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 6. Official Signatures & School Contact
                _formSectionCard(
                  title: 'Official Head Teacher Stamp & Contact',
                  icon: Icons.verified_outlined,
                  children: [
                    TextField(
                      controller: _htCtrl,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      decoration: const InputDecoration(
                        labelText: 'Head Teacher / Incharge Name',
                        hintText: 'For Monthly Register and SLC headers',
                        prefixIcon: Icon(Icons.badge_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'School Landline / Official Mobile',
                        prefixIcon: Icon(Icons.phone_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Physical & Postal Address',
                        prefixIcon: Icon(Icons.map_outlined, size: 19),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Sticky Bottom Save Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(context).padding.bottom + 12,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(top: BorderSide(color: AppTheme.bentoBorder(context))),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryCtaBg(context),
                  foregroundColor: AppTheme.primaryCtaFg(context),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: const Text(
                  'Save School Profile Configuration',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                onPressed: () async {
                  await _controller.saveSchoolSetup(
                    name: _nameCtrl.text.trim(),
                    code: _codeCtrl.text.trim(),
                    address: _addressCtrl.text.trim(),
                    phone: _phoneCtrl.text.trim(),
                    schoolType: _schoolType,
                    district: _districtCtrl.text.trim(),
                    tehsil: _tehsilCtrl.text.trim(),
                    circleOffice: _circleCtrl.text.trim(),
                    climateZone: _climateZone,
                    openingTime: _openCtrl.text.trim(),
                    closingTime: _closeCtrl.text.trim(),
                    lateCutoffTime: _cutoffCtrl.text.trim(),
                    headTeacherName: _htCtrl.text.trim(),
                  );
                  Get.snackbar(
                    'Profile Updated',
                    'School configuration and bell timings saved successfully.',
                    backgroundColor: const Color(0xFFDCFCE7),
                    colorText: const Color(0xFF166534),
                    snackPosition: SnackPosition.TOP,
                  );
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryOption({
    required String type,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _schoolType == type;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _schoolType = type),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.1) : AppTheme.iconTileBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : AppTheme.bentoBorder(context),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 24, color: isSelected ? color : AppTheme.muted(context)),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? color : AppTheme.headline(context),
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? color : AppTheme.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timingCard({
    required String title,
    required String timeText,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 5),
              Text(
                timeText.isEmpty ? '--:--' : timeText,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _climateOption({
    required String zoneKey,
    required String title,
    required String desc,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _climateZone == zoneKey;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _climateZone = zoneKey),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.08) : AppTheme.iconTileBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : AppTheme.bentoBorder(context),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: isSelected ? color : AppTheme.muted(context)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isSelected ? color : AppTheme.headline(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9.5, color: AppTheme.muted(context), height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _groupCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.brand(context)),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.headline(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

// ===========================================================================
// SUB-PAGE 2: Primary Classes & Form Masters Management (Compact & Executive)
// ===========================================================================
class ClassesManagementSubPage extends StatelessWidget {
  const ClassesManagementSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final attCtrl = Get.find<AttendanceController>();
    final adminCtrl = Get.find<AdminController>();
    final authCtrl = Get.find<AuthController>();

    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final cardBg = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final brandColor = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'Classes & Form Masters',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textPrimary),
        ),
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Import Classes CSV',
            icon: const Icon(Icons.upload_file_rounded, size: 20),
            onPressed: () => _showAdminCsvImportSheet(
              context: context,
              title: 'Import Classes & Sections (CSV)',
              formatHint: 'Class Name, Numeric Level, Section Name\nExample:\nClass Kachi, 0, Section A\nClass 1st, 1, Section A',
              hintText: 'Class Kachi, 0, Section A\nClass 1st, 1, Section A',
              onImport: (csv) => adminCtrl.importClassesFromCsv(csv),
            ),
          ),
        ],
      ),
      body: Obx(() {
        final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;
        final classes = attCtrl.classesList;
        final activeClassId = attCtrl.selectedClass.value?.id;
        final totalStudents = attCtrl.schoolTotalActiveStudents.value;
        final assignedCount = classes.where((c) {
          final name = attCtrl.classFormMasterNameMap[c.id];
          return name != null && name.trim().isNotEmpty && name != 'Unassigned';
        }).length;

        return Column(
          children: [
            // Samsung One UI 22px Inset Summary Card
            Container(
              margin: EdgeInsets.fromLTRB(
                Responsive.pagePadding(context),
                4,
                Responsive.pagePadding(context),
                4,
              ),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(22),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  _compactStatChip(
                    icon: Icons.class_rounded,
                    label: 'Classes',
                    value: '${classes.length}',
                    color: brandColor,
                    bg: brandColor.withValues(alpha: isDark ? 0.2 : 0.08),
                  ),
                  const SizedBox(width: 8),
                  _compactStatChip(
                    icon: Icons.groups_rounded,
                    label: 'Total Roll',
                    value: '$totalStudents',
                    color: const Color(0xFF1D4ED8),
                    bg: const Color(0xFF1D4ED8).withValues(alpha: isDark ? 0.2 : 0.08),
                  ),
                  const SizedBox(width: 8),
                  _compactStatChip(
                    icon: Icons.verified_user_rounded,
                    label: 'In-Charge',
                    value: '$assignedCount/${classes.length}',
                    color: assignedCount == classes.length ? const Color(0xFF15803D) : const Color(0xFFB45309),
                    bg: (assignedCount == classes.length ? const Color(0xFF15803D) : const Color(0xFFB45309)).withValues(alpha: isDark ? 0.2 : 0.08),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderColor),

            // Clean, Executive 2-Column Class Grid
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  Responsive.pagePadding(context),
                  14,
                  Responsive.pagePadding(context),
                  24,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: Responsive.gridColumns(context, compact: 2, medium: 3, expanded: 4),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.06,
                ),
                itemCount: classes.length,
                itemBuilder: (ctx, i) {
                  final c = classes[i];
                  final isCurrent = c.id == activeClassId;
                  final enrolled = attCtrl.classEnrollmentMap[c.id] ?? 0;
                  final fmName = attCtrl.classFormMasterNameMap[c.id];
                  final hasFm = fmName != null && fmName.trim().isNotEmpty && fmName != 'Unassigned';

                  return Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surface(context),
                      borderRadius: BorderRadius.circular(22),
                      border: isCurrent ? Border.all(color: brandColor, width: 1.8) : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: isAdmin
                            ? () => showAssignFormMasterSheet(context, c)
                            : () => attCtrl.switchClassById(c.id),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Row: Circular One UI Grade Badge + Active/Menu
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isCurrent ? brandColor : brandColor.withValues(alpha: isDark ? 0.22 : 0.11),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    c.numericLevel == 0 ? 'K' : '${c.numericLevel}',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: isCurrent ? AppTheme.primaryCtaFg(context) : brandColor,
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isCurrent)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF064E3B).withValues(alpha: 0.4)
                                              : const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'ACTIVE',
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w900,
                                            color: isDark ? const Color(0xFF86EFAC) : brandColor,
                                          ),
                                        ),
                                      ),
                                    if (isAdmin)
                                      PopupMenuButton<String>(
                                        padding: EdgeInsets.zero,
                                        icon: Icon(Icons.more_vert_rounded, size: 18, color: textSecondary),
                                        color: cardBg,
                                        onSelected: (action) {
                                          if (action == 'assign') {
                                            showAssignFormMasterSheet(context, c);
                                          } else if (action == 'active') {
                                            attCtrl.switchClassById(c.id);
                                          } else if (action == 'rename') {
                                            final nameCtrl = TextEditingController(text: c.name);
                                            showDialog<void>(
                                              context: context,
                                              builder: (dCtx) => AlertDialog(
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                title: const Text(
                                                  'Rename Class',
                                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                                ),
                                                content: TextField(
                                                  controller: nameCtrl,
                                                  autofocus: true,
                                                  textCapitalization: TextCapitalization.words,
                                                  decoration: InputDecoration(
                                                    labelText: 'New Class Name',
                                                    hintText: 'e.g. Grade 1 / Class 1',
                                                    isDense: true,
                                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(dCtx),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () async {
                                                      final val = nameCtrl.text.trim();
                                                      if (val.isEmpty) return;
                                                      Navigator.pop(dCtx);
                                                      await adminCtrl.renameClass(classId: c.id, newName: val);
                                                    },
                                                    child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w800)),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(value: 'assign', child: Text('Assign Form Master', style: TextStyle(fontSize: 13))),
                                          PopupMenuItem(value: 'active', child: Text('Set Active Class', style: TextStyle(fontSize: 13))),
                                          PopupMenuItem(value: 'rename', child: Text('Rename Class', style: TextStyle(fontSize: 13))),
                                        ],
                                      ),
                                  ],
                                ),
                              ],
                            ),

                            const Spacer(),

                            // Middle: Class Name & Enrollment
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$enrolled ${enrolled == 1 ? "Student" : "Students"}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),

                            const SizedBox(height: 10),

                            // Bottom: Clean Full-Width Form Master Pill
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              decoration: BoxDecoration(
                                color: hasFm
                                    ? (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFF0FDF4))
                                    : (isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFFFBEB)),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: hasFm
                                      ? (isDark ? const Color(0xFF064E3B) : const Color(0xFFBBF7D0))
                                      : (isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hasFm ? Icons.person_pin_rounded : Icons.person_add_alt_1_rounded,
                                    size: 13.5,
                                    color: hasFm
                                        ? (isDark ? const Color(0xFF86EFAC) : brandColor)
                                        : (isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      hasFm ? fmName : 'Assign Teacher',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: hasFm
                                            ? (isDark ? const Color(0xFF86EFAC) : brandColor)
                                            : (isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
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
                  ),
                  );
                },
              ),
            ),

            if (isAdmin)
              Container(
                padding: EdgeInsets.fromLTRB(
                  14,
                  10,
                  14,
                  MediaQuery.of(context).padding.bottom + 10,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryCtaBg(context),
                      foregroundColor: AppTheme.primaryCtaFg(context),
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text(
                      'Add New Class & Assign Form Master',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    onPressed: () => _showAddClassSheet(context, adminCtrl, attCtrl),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _compactStatChip({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color bg,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: color.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddClassSheet(
    BuildContext context,
    AdminController adminCtrl,
    AttendanceController attCtrl,
  ) {
    final classNameCtrl = TextEditingController();
    final secNameCtrl = TextEditingController(text: 'Section A');
    String? selectedTeacherId = adminCtrl.teachers.firstOrNull?.id;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create New Class & Section',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Add a new grade/section and assign its Form Master (Class Teacher).',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: classNameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Class Name (e.g. Class 5th - B / Class 6th)',
                  prefixIcon: Icon(Icons.class_outlined, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: secNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Section Name',
                  prefixIcon: Icon(Icons.grid_view_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: selectedTeacherId,
                decoration: const InputDecoration(
                  labelText: 'Form Master (Class Teacher)',
                  prefixIcon: Icon(Icons.person_pin_outlined, size: 19),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Unassigned'),
                  ),
                  ...adminCtrl.teachers.map(
                    (t) => DropdownMenuItem<String?>(
                      value: t.id,
                      child: Text(t.name),
                    ),
                  ),
                ],
                onChanged: (v) => setModalState(() => selectedTeacherId = v),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    if (classNameCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    await adminCtrl.addClassSection(
                      className: classNameCtrl.text.trim(),
                      numericLevel: attCtrl.classesList.length,
                      sectionName: secNameCtrl.text.trim().isEmpty
                          ? 'Section A'
                          : secNameCtrl.text.trim(),
                      teacherId: selectedTeacherId,
                    );
                  },
                  child: const Text(
                    'Create Class & Assign Form Master',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// SUB-PAGE 3: Teachers & PST Staff Management
// ===========================================================================
class TeachersManagementSubPage extends StatelessWidget {
  const TeachersManagementSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<AdminController>();
    final attCtrl = Get.find<AttendanceController>();
    final authCtrl = Get.find<AuthController>();
    final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;

    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final cardBg = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'School Faculty & Staff (اسٹاف)',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: textPrimary),
        ),
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Import Staff CSV',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => _showAdminCsvImportSheet(
              context: context,
              title: 'Import Faculty & Staff (CSV)',
              formatHint: 'Full Name, Email, Phone, Role, Designation, CNIC, PIN\nExample:\nAli Khan, ali@gps.edu.pk, 03001234567, teacher, PST, 17301-1234567-1, 1234',
              hintText: 'Ali Khan, ali@gps.edu.pk, 03001234567, teacher, PST, 17301-1234567-1, 1234',
              onImport: (csv) => adminCtrl.importStaffFromCsv(csv),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Obx(() {
              final staff = adminCtrl.teachers;
              if (staff.isEmpty) {
                return Center(
                  child: Text('No teaching or support staff registered yet.', style: TextStyle(color: textSecondary)),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: staff.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final u = staff[i];
                  final isHT = u.role == 'admin';
                  final designation = u.designation ?? (isHT ? 'Head Teacher' : 'Teacher');

                  // Find assigned class name & id
                  String? assignedClassName;
                  String? assignedClassId;
                  for (final entry in attCtrl.classFormMasterIdMap.entries) {
                    if (entry.value == u.id) {
                      final cls = attCtrl.classesList.firstWhereOrNull((c) => c.id == entry.key);
                      assignedClassName = cls?.name;
                      assignedClassId = entry.key;
                      break;
                    }
                  }

                  final isSupport = designation.contains('Class IV') ||
                      designation.contains('Naib Qasid') ||
                      designation.contains('Chowkidar') ||
                      designation.contains('Mali') ||
                      designation.contains('Sweeper');

                  return Container(
                    decoration: _groupCardDecoration(context),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      leading: _buildTeacherAvatar(u),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              u.name,
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: textPrimary),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: isHT
                                  ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFEF3C7))
                                  : isSupport
                                      ? (isDark ? const Color(0xFF581C87).withValues(alpha: 0.35) : const Color(0xFFF3E8FF))
                                      : AppTheme.brandSoftBg(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isHT
                                  ? 'ADMIN'
                                  : isSupport
                                      ? 'SUPPORT'
                                      : 'TEACHING',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: isHT
                                    ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                                    : isSupport
                                        ? (isDark ? const Color(0xFFD8B4FE) : const Color(0xFF6B21A8))
                                        : AppTheme.onBrandSoftBg(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(
                            designation,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                assignedClassName != null ? Icons.verified_rounded : Icons.radio_button_unchecked_rounded,
                                size: 13,
                                color: assignedClassName != null
                                    ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534))
                                    : textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  assignedClassName != null
                                      ? 'Form Master: $assignedClassName'
                                      : 'No Class Assigned',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: assignedClassName != null ? FontWeight.w700 : FontWeight.w500,
                                    color: assignedClassName != null
                                        ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534))
                                        : textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isAdmin && u.id != authCtrl.currentUser.value?.id)
                            IconButton(
                              tooltip: 'Remove Staff Member',
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.all(4),
                              constraints: const BoxConstraints(),
                              icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.colorScheme.error),
                              onPressed: () {
                                final confirmCtrl = TextEditingController();
                                showDialog<void>(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (dCtx) => StatefulBuilder(
                                    builder: (context, setModal) {
                                      final ok = confirmCtrl.text.trim() == 'DELETE';
                                      return AlertDialog(
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                        title: Text(
                                          'Remove ${u.name}?',
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                        ),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'This will deactivate ${u.name} from school staff and unassign any Form Master class. Historical attendance records remain preserved.',
                                              style: TextStyle(fontSize: 12.5, color: textSecondary, height: 1.35),
                                            ),
                                            const SizedBox(height: 12),
                                            const Text(
                                              'Type DELETE below to confirm:',
                                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                            ),
                                            const SizedBox(height: 6),
                                            TextField(
                                              controller: confirmCtrl,
                                              autofocus: true,
                                              textCapitalization: TextCapitalization.characters,
                                              onChanged: (_) => setModal(() {}),
                                              decoration: InputDecoration(
                                                hintText: 'DELETE',
                                                isDense: true,
                                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(dCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: context.colorScheme.error,
                                              foregroundColor: context.colorScheme.onError,
                                            ),
                                            onPressed: ok
                                                ? () async {
                                                    Navigator.pop(dCtx);
                                                    await adminCtrl.deleteTeacher(
                                                      teacher: u,
                                                      confirmationText: confirmCtrl.text,
                                                    );
                                                  }
                                                : null,
                                            child: const Text('Remove Staff', style: TextStyle(fontWeight: FontWeight.w800)),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          Icon(Icons.chevron_right_rounded, size: 22, color: textSecondary),
                        ],
                      ),
                      onTap: () {
                        final currentId = authCtrl.currentUser.value?.id;
                        if (currentId != null && u.id == currentId) {
                          Get.to(() => const EditProfileView());
                        } else if (isAdmin) {
                          _showEditStaffSheet(context, u, assignedClassId);
                        } else {
                          _showStaffBasicInfoSheet(context, u, assignedClassName);
                        }
                      },
                    ),
                  );
                },
              );
            }),
          ),
          if (isAdmin)
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              decoration: BoxDecoration(
                color: cardBg,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryCtaBg(context),
                    foregroundColor: AppTheme.primaryCtaFg(context),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: const Text(
                    'Register Staff Member (اسٹاف اندراج)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  onPressed: () => Get.to(() => const RegisterTeacherView()),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showStaffBasicInfoSheet(BuildContext context, User u, String? assignedClassName) {
    final isAdminRole = u.role == 'admin' || u.role == 'head_teacher';
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildTeacherAvatar(u),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                u.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isAdminRole ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                isAdminRole ? 'ADMIN' : 'FACULTY',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: isAdminRole ? const Color(0xFF92400E) : const Color(0xFF166534),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (u.designation ?? '').isNotEmpty ? u.designation! : 'Faculty Member',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _staffInfoRow(
                      Icons.class_outlined,
                      'Assigned Class',
                      assignedClassName ?? 'Not Assigned',
                    ),
                    if ((u.phone ?? '').isNotEmpty) ...[
                      const Divider(height: 14, color: Color(0xFFE2E8F0)),
                      _staffInfoRow(Icons.phone_outlined, 'Phone', u.phone!),
                    ],
                    if ((u.email ?? '').isNotEmpty) ...[
                      const Divider(height: 14, color: Color(0xFFE2E8F0)),
                      _staffInfoRow(Icons.mail_outline_rounded, 'Email', u.email!),
                    ],
                    if ((u.cnic ?? '').isNotEmpty) ...[
                      const Divider(height: 14, color: Color(0xFFE2E8F0)),
                      _staffInfoRow(Icons.credit_card_outlined, 'CNIC', u.cnic!),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _staffInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primaryDark),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherAvatar(User u) {
    final isHT = u.role == 'admin';
    return StaffAvatar(
      name: u.name,
      avatarUrl: u.avatarUrl,
      size: 44,
      borderRadius: 22,
      fallbackBgColor: isHT ? const Color(0xFFFEF3C7) : AppColors.primaryLight,
      fallbackTextColor: isHT ? const Color(0xFF92400E) : AppColors.primaryDark,
    );
  }
}

// ===========================================================================
// SUB-PAGE 4: Gazetted Holidays & Calendar Management (KP E&SED & Malakand)
// ===========================================================================
class HolidaysManagementSubPage extends StatelessWidget {
  const HolidaysManagementSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<AdminController>();
    final authCtrl = Get.find<AuthController>();
    final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;

    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final cardBg = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final brandColor = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'School Calendar & Holidays',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: textPrimary),
        ),
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Sync Official Gazetted Holidays',
              icon: const Icon(Icons.sync_rounded),
              onPressed: () => adminCtrl.syncOfficialKpkGazettedHolidays(),
            ),
        ],
      ),
      body: Column(
        children: [
          // Institutional Notification Presets Banner (Admin only)
          if (isAdmin)
            Container(
              width: double.infinity,
              color: cardBg,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 15, color: brandColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Gazetted Calendar & Break Presets',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: brandColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _presetChip(
                          icon: Icons.event_available_rounded,
                          label: 'Sync 2026 Gazetted Holidays (15d)',
                          color: brandColor,
                          onTap: () => adminCtrl.syncOfficialKpkGazettedHolidays(),
                        ),
                        const SizedBox(width: 8),
                        _presetChip(
                          icon: Icons.wb_sunny_outlined,
                          label: 'Winter Vacation (Jan 1–15)',
                          color: const Color(0xFFD97706),
                          onTap: () => adminCtrl.addHolidayRange(
                            start: DateTime(2026, 1, 1),
                            end: DateTime(2026, 1, 15),
                            description: 'Winter Vacation',
                          ),
                        ),
                        const SizedBox(width: 8),
                        _presetChip(
                          icon: Icons.ac_unit_rounded,
                          label: 'Summer Vacation (Jul 1–31)',
                          color: const Color(0xFF0284C7),
                          onTap: () => adminCtrl.addHolidayRange(
                            start: DateTime(2026, 7, 1),
                            end: DateTime(2026, 7, 31),
                            description: 'Summer Vacation',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (isAdmin) Divider(height: 1, color: borderColor),
          Expanded(
            child: Obx(() {
              final holidays = adminCtrl.holidays;
              if (holidays.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      isAdmin
                          ? 'No gazetted holidays configured yet. Tap "Sync 2026 Gazetted Holidays" above or add dates below.'
                          : 'No holidays scheduled yet in the academic calendar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textSecondary),
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: holidays.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final h = holidays[i];
                  final parsed = DateTime.tryParse(h.date);
                  final formattedDate = parsed != null
                      ? DateFormat('EEE, dd MMM yyyy').format(parsed)
                      : h.date;

                  return Container(
                    decoration: _groupCardDecoration(context),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.event_busy_rounded, color: Color(0xFFD97706)),
                      ),
                      title: Text(
                        h.description,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: textPrimary),
                      ),
                      subtitle: Text(
                        '$formattedDate (${h.date})  •  Excluded from Working Days',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      trailing: isAdmin
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.absent),
                              tooltip: 'Remove Holiday',
                              onPressed: () => adminCtrl.removeHoliday(h.id),
                            )
                          : null,
                    ),
                  );
                },
              );
            }),
          ),
          if (isAdmin)
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              decoration: BoxDecoration(
                color: cardBg,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: brandColor,
                          side: BorderSide(color: brandColor, width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.date_range_rounded, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Add Vacation Range',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                        ),
                        onPressed: () => _showAddHolidayRangeSheet(context, adminCtrl),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryCtaBg(context),
                          foregroundColor: AppTheme.primaryCtaFg(context),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Add Single Holiday',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                        ),
                        onPressed: () => _showAddHolidaySheet(context, adminCtrl),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _presetChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddHolidaySheet(BuildContext context, AdminController adminCtrl) {
    final descCtrl = TextEditingController();
    DateTime pickedDate = DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Non-Instructional Holiday',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Students will not be marked absent on gazetted holidays.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Holiday Title (e.g. Eid-ul-Fitr / DEO Notification)',
                  prefixIcon: Icon(Icons.celebration_outlined, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: pickedDate,
                    firstDate: DateTime(2025),
                    lastDate: DateTime(2030),
                  );
                  if (p != null) setModalState(() => pickedDate = p);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.bgLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.primaryDark),
                      const SizedBox(width: 10),
                      const Text(
                        'Holiday Date:',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('EEE, dd MMM yyyy').format(pickedDate),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    if (descCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    await adminCtrl.addHoliday(
                      DateFormat('yyyy-MM-dd').format(pickedDate),
                      descCtrl.text.trim(),
                    );
                  },
                  child: const Text(
                    'Save Holiday to Calendar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddHolidayRangeSheet(BuildContext context, AdminController adminCtrl) {
    final descCtrl = TextEditingController(text: 'School Vacation / Closure');
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime(startDate.year, startDate.month, startDate.day + 4);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Multi-Day Vacation / Closure Range',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Automatically adds all non-Sunday dates in the range (Winter/Summer Break, Eid, or DEO/DC Malakand closure).',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Vacation / Notification Title',
                  prefixIcon: Icon(Icons.date_range_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2025),
                    lastDate: DateTime(2030),
                    initialDateRange: DateTimeRange(start: startDate, end: endDate),
                  );
                  if (picked != null) {
                    setModalState(() {
                      startDate = picked.start;
                      endDate = picked.end;
                    });
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.bgLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_rounded, size: 18, color: AppColors.primaryDark),
                      const SizedBox(width: 10),
                      const Text(
                        'Range:',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const Spacer(),
                      Text(
                        '${DateFormat('dd MMM yyyy').format(startDate)} – ${DateFormat('dd MMM yyyy').format(endDate)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    if (descCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    await adminCtrl.addHolidayRange(
                      start: startDate,
                      end: endDate,
                      description: descCtrl.text.trim(),
                    );
                  },
                  child: const Text(
                    'Add Vacation Range to Calendar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// SUB-PAGE 5: Correction Approvals & Tamper-Evident Audit Trail
// ===========================================================================
class ApprovalsAuditSubPage extends StatefulWidget {
  const ApprovalsAuditSubPage({super.key});

  @override
  State<ApprovalsAuditSubPage> createState() => _ApprovalsAuditSubPageState();
}

class _ApprovalsAuditSubPageState extends State<ApprovalsAuditSubPage> {
  int _selectedSegment = 0; // 0 = Correction Requests, 1 = Audit Trail

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<AdminController>();
    final authCtrl = Get.find<AuthController>();

    final textPrimary = AppTheme.headline(context);
    final cardBg = AppTheme.surface(context);

    return Scaffold(
      backgroundColor: AppTheme.canvas(context),
      appBar: AppBar(
        title: Text(
          'Approvals & Audit Trail',
          style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.35, color: textPrimary),
        ),
        backgroundColor: AppTheme.canvas(context),
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: AdaptiveContentContainer(
        maxWidth: 960,
        child: Obx(() {
          final requests = adminCtrl.correctionRequests;
          final logs = adminCtrl.auditLogs;
          final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;

          return Column(
            children: [
              // Samsung One UI 22px Inset Segmented Pill Switcher
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    Expanded(
                      child: _segmentPill(
                        index: 0,
                        label: 'Requests (${requests.length})',
                        icon: Icons.rule_rounded,
                        context: context,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _segmentPill(
                        index: 1,
                        label: 'Audit Trail (${logs.length})',
                        icon: Icons.history_edu_rounded,
                        context: context,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _selectedSegment == 0
                    ? _buildRequestsList(requests, isAdmin, adminCtrl, context)
                    : _buildAuditLogsList(logs, context),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _segmentPill({
    required int index,
    required String label,
    required IconData icon,
    required BuildContext context,
  }) {
    final selected = _selectedSegment == index;
    final brandColor = AppTheme.brand(context);
    final textSecondary = AppTheme.muted(context);

    return Material(
      color: selected ? brandColor : Colors.transparent,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _selectedSegment = index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppTheme.primaryCtaFg(context) : textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppTheme.primaryCtaFg(context) : textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestsList(
    List<dynamic> requests,
    bool isAdmin,
    AdminController controller,
    BuildContext context,
  ) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);

    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No correction requests submitted. Edits to locked attendance registers appear here for Head Teacher review.',
            textAlign: TextAlign.center,
            style: TextStyle(color: textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final r = requests[i];
        final isPending = r.status == 'pending';
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: _groupCardDecoration(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${r.studentName}  •  ${r.date}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textPrimary),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isPending
                          ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFEF3C7))
                          : r.status == 'approved'
                              ? (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFDCFCE7))
                              : (isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.35) : const Color(0xFFFEE2E2)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      r.status.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: isPending
                            ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                            : r.status == 'approved'
                                ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534))
                                : (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                (r.proposedStatus == 'reopen_register' || r.studentId == '__reopen_register__')
                    ? 'Action: Reopen Locked Attendance Register'
                    : 'Change: ${r.oldStatus.toUpperCase()} → ${r.proposedStatus.toUpperCase()}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: brandColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Reason: ${r.reason} (Requested by ${r.requestedByName})',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              if (isPending && isAdmin) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.absent,
                          side: const BorderSide(color: AppColors.absent),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 17),
                        label: const Text('Reject'),
                        onPressed: () => controller.decideCorrectionRequest(r, 'rejected'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.present,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.check_rounded, size: 17),
                        label: const Text('Approve'),
                        onPressed: () => controller.decideCorrectionRequest(r, 'approved'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildAuditLogsList(List<dynamic> logs, BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final brandColor = AppTheme.brand(context);

    if (logs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No attendance audit logs recorded yet.',
            style: TextStyle(color: textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final l = logs[i];
        final dt = DateFormat('dd MMM yyyy, hh:mm a')
            .format(DateTime.fromMillisecondsSinceEpoch(l.createdAt));
        return Container(
          decoration: _groupCardDecoration(context),
          child: ListTile(
            dense: true,
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: brandColor.withValues(alpha: isDark ? 0.2 : 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.history_edu_rounded, size: 19, color: brandColor),
            ),
            title: Text(
              '${(l.oldStatus ?? "none").toUpperCase()} → ${l.newStatus.toUpperCase()}  (${l.attendanceRecordId})',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: textPrimary),
            ),
            subtitle: Text(
              'Reason: ${l.reason}\nBy ${l.changedByUserId}  •  $dt',
              style: TextStyle(fontSize: 11, color: textSecondary),
            ),
          ),
        );
      },
    );
  }
}

void _showAdminCsvImportSheet({
  required BuildContext context,
  required String title,
  required String formatHint,
  required String hintText,
  required Future<int> Function(String csv) onImport,
}) {
  final csvCtrl = TextEditingController();
  String? selectedFileName;
  bool isImporting = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (context, setModalState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Upload a .csv file from your device or paste rows below.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: Text(selectedFileName ?? 'Choose .CSV File'),
                  onPressed: isImporting
                      ? null
                      : () async {
                          final picked = await FilePicker.pickFile(
                            type: FileType.custom,
                            allowedExtensions: ['csv', 'txt'],
                          );
                          if (picked != null && picked.path != null) {
                            final file = File(picked.path!);
                            final content = await file.readAsString();
                            setModalState(() {
                              selectedFileName = picked.name;
                              csvCtrl.text = content;
                            });
                          }
                        },
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.bgLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    formatHint,
                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: csvCtrl,
                  maxLines: 6,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  decoration: InputDecoration(
                    hintText: hintText,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: isImporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: Text(
                      isImporting ? 'Importing...' : 'Import CSV Rows',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: isImporting
                        ? null
                        : () async {
                            final raw = csvCtrl.text.trim();
                            if (raw.isEmpty) {
                              Get.snackbar('Input Required', 'Please select a CSV file or paste rows first.');
                              return;
                            }
                            setModalState(() => isImporting = true);
                            try {
                              await onImport(raw);
                              if (ctx.mounted) Navigator.pop(ctx);
                            } finally {
                              if (ctx.mounted) setModalState(() => isImporting = false);
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _showEditStaffSheet(
  BuildContext context,
  User u,
  String? currentClassId,
) async {
  final adminCtrl = Get.find<AdminController>();
  final goshwaraProf = await adminCtrl.studentRepository.getTeacherGoshwaraProfile(u.id);
  if (!context.mounted) return;

  final nameCtrl = TextEditingController(text: u.name);
  final emailCtrl = TextEditingController(text: u.email ?? '');
  final phoneCtrl = TextEditingController(text: u.phone ?? '');
  final cnicCtrl = TextEditingController(text: u.cnic ?? '');
  final desigCtrl = TextEditingController(text: u.designation ?? '');
  final passwordCtrl = TextEditingController();

  String selectedRole = u.role.toLowerCase() == 'admin' ? 'admin' : 'teacher';
  bool isTeaching = goshwaraProf.isTeaching;
  String? selectedClassId = isTeaching ? currentClassId : null;
  bool changePassword = false;
  bool obscurePwd = true;
  bool isSaving = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (modalCtx, setModalState) {
        final canvas = AppTheme.canvas(modalCtx);
        final surface = AppTheme.surface(modalCtx);
        final headline = AppTheme.headline(modalCtx);
        final muted = AppTheme.muted(modalCtx);
        final brand = AppTheme.brand(modalCtx);

        InputDecoration oneUiDeco(String label, {Widget? suffixIcon}) => InputDecoration(
              labelText: label,
              isDense: true,
              filled: true,
              fillColor: canvas,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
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
                borderSide: BorderSide(color: brand, width: 1.4),
              ),
              suffixIcon: suffixIcon,
            );

        Widget readOnlyRow(IconData icon, String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(icon, size: 17, color: muted),
                  const SizedBox(width: 10),
                  Text(label, style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      value.trim().isEmpty ? 'Not set' : value.trim(),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: value.trim().isEmpty ? muted : headline,
                      ),
                    ),
                  ),
                ],
              ),
            );

        return Container(
          height: MediaQuery.of(modalCtx).size.height * 0.88,
          decoration: BoxDecoration(
            color: canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.brandSoftBg(modalCtx),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.manage_accounts_rounded, color: brand, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.name,
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: headline),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Manage Role, Class & Account',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: muted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    // Card 1: Read-Only Staff Personal Details
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 15, color: muted),
                              const SizedBox(width: 6),
                              Text(
                                'Personal Details (Staff Managed)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: muted),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          readOnlyRow(Icons.person_outline_rounded, 'Name', nameCtrl.text),
                          Divider(height: 1, color: AppTheme.bentoBorder(modalCtx).withValues(alpha: 0.4)),
                          readOnlyRow(Icons.badge_outlined, 'CNIC', cnicCtrl.text),
                          Divider(height: 1, color: AppTheme.bentoBorder(modalCtx).withValues(alpha: 0.4)),
                          readOnlyRow(Icons.phone_outlined, 'Phone', phoneCtrl.text),
                          Divider(height: 1, color: AppTheme.bentoBorder(modalCtx).withValues(alpha: 0.4)),
                          readOnlyRow(Icons.email_outlined, 'Email', emailCtrl.text),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Card 2: Admin Assignment & Role Controls
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: canvas,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: SwitchListTile.adaptive(
                              dense: true,
                              title: Text(
                                isTeaching ? 'Teaching Staff' : 'Non-Teaching Staff',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: headline),
                              ),
                              subtitle: Text(
                                isTeaching
                                    ? 'Can be assigned as Form Master to a class'
                                    : 'Class assignment disabled for non-teaching staff',
                                style: TextStyle(fontSize: 11.5, color: muted),
                              ),
                              value: isTeaching,
                              onChanged: (val) {
                                setModalState(() {
                                  isTeaching = val;
                                  if (!val) {
                                    selectedClassId = null;
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: desigCtrl,
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: headline),
                            decoration: oneUiDeco('Designation (e.g. PSHT, PST, Chowkidar)'),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: selectedRole,
                            decoration: oneUiDeco('Account Role'),
                            items: const [
                              DropdownMenuItem(value: 'teacher', child: Text('Staff / Teacher')),
                              DropdownMenuItem(value: 'admin', child: Text('Head Teacher / Admin')),
                            ],
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedRole = val);
                            },
                          ),
                          const SizedBox(height: 12),
                          if (isTeaching)
                            Builder(
                              builder: (_) {
                                final attCtrl = Get.find<AttendanceController>();
                                return DropdownButtonFormField<String?>(
                                  key: ValueKey('cls_${selectedClassId ?? 'none'}'),
                                  initialValue: attCtrl.classesList.any((c) => c.id == selectedClassId)
                                      ? selectedClassId
                                      : null,
                                  decoration: oneUiDeco('Assign Form Master Class'),
                                  items: [
                                    const DropdownMenuItem<String?>(value: null, child: Text('No Class Assigned')),
                                    ...attCtrl.classesList.map(
                                      (c) => DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                                    ),
                                  ],
                                  onChanged: (val) => setModalState(() => selectedClassId = val),
                                );
                              },
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: canvas,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 16, color: muted),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Class assignment is disabled for Non-Teaching staff.',
                                      style: TextStyle(fontSize: 11.5, color: muted),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: canvas,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                SwitchListTile.adaptive(
                                  dense: true,
                                  title: Text(
                                    'Change Login Password',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: headline),
                                  ),
                                  subtitle: Text(
                                    changePassword
                                        ? 'Enter a new password below'
                                        : 'Off • Existing password stays unchanged',
                                    style: TextStyle(fontSize: 11, color: muted),
                                  ),
                                  value: changePassword,
                                  onChanged: (val) {
                                    setModalState(() {
                                      changePassword = val;
                                      if (!val) passwordCtrl.clear();
                                    });
                                  },
                                ),
                                if (changePassword)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                    child: TextField(
                                      controller: passwordCtrl,
                                      obscureText: obscurePwd,
                                      enableSuggestions: false,
                                      autocorrect: false,
                                      autofillHints: null,
                                      decoration: oneUiDeco(
                                        'New Password',
                                        suffixIcon: IconButton(
                                          icon: Icon(
                                            obscurePwd ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                            size: 18,
                                          ),
                                          onPressed: () => setModalState(() => obscurePwd = !obscurePwd),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: brand,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      icon: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded, size: 20),
                      label: Text(
                        isSaving ? 'Saving...' : 'Save Changes',
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      onPressed: isSaving
                          ? null
                          : () async {
                              setModalState(() => isSaving = true);
                              try {
                                await adminCtrl.updateTeacherProfile(
                                  teacherId: u.id,
                                  designation: desigCtrl.text.trim(),
                                  role: selectedRole,
                                  password: (changePassword && passwordCtrl.text.trim().isNotEmpty)
                                      ? passwordCtrl.text.trim()
                                      : null,
                                  isTeaching: isTeaching,
                                  assignedClassId: isTeaching ? (selectedClassId ?? '') : '',
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                              } finally {
                                if (ctx.mounted) setModalState(() => isSaving = false);
                              }
                            },
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
