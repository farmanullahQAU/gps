import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/attendance_charts.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/subscription_renewal_banner.dart';
import '../../admin/admin_controller.dart';
import '../../admin/views/admin_setup_view.dart';
import '../../attendance/attendance_controller.dart';
import '../../attendance/views/attendance_view.dart';
import '../../attendance/views/student_insights_view.dart';
import '../../auth/auth_controller.dart';
import '../../students/views/students_list_view.dart';

// ---------------------------------------------------------------------------
// Design Tokens (Material 3 — Navy & White)
// ---------------------------------------------------------------------------
const double _kRadius = 24; // Samsung One UI generous squircle radius
const double _kGap = 12;

const _kTabular = [ui.FontFeature.tabularFigures()];

/// Samsung One UI native squircle surface — uses AppTheme.surface(context)
/// so cards contrast cleanly against the canvas in BOTH Light and Dark mode.
BoxDecoration _enterprisePanel(BuildContext context, {double radius = _kRadius}) {
  return BoxDecoration(
    color: AppTheme.surface(context),
    borderRadius: BorderRadius.circular(radius),
  );
}

/// Samsung One UI–inspired Adaptive Home Dashboard:
/// - Generous 24px squircle cards on soft cool canvas, zero heavy borders
/// - Calm, spacious attendance overview + 2x2 squircle directory
/// - Signature One UI Stadium Pill "Take Attendance" CTA
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final attCtrl = Get.find<AttendanceController>();
    final headline = AppTheme.headline(context);
    final isTablet = Responsive.isTabletOrLarger(context);
    final isExpanded = Responsive.isExpanded(context);
    final gutter = Responsive.pagePadding(context);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: headline,
            onRefresh: attCtrl.loadStudentsAndAttendance,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 20),
              child: AdaptiveContentContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _EmailVerificationBanner(),
                    const _SubscriptionRenewalSlot(),
                    if (isExpanded)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(
                            flex: 5,
                            child: _TodayAttendanceCard(),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: const [
                                    _SectionTitle('Management'),
                                    _TakeAttendanceButton(compact: false),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const _QuickAccessSection(),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      const _TodayAttendanceCard(),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const _SectionTitle('Management'),
                          if (isTablet) const _TakeAttendanceButton(compact: false),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const _QuickAccessSection(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!isTablet)
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 14),
            child: const _TakeAttendanceButton(compact: true),
          ),
      ],
    );
  }
}

String _takeAttendanceLabel(int pendingLeaves) =>
    pendingLeaves > 0 ? 'Take Attendance ($pendingLeaves Leave)' : 'Take Attendance';

/// Signature Samsung One UI Stadium Pill CTA.
class _TakeAttendanceButton extends StatelessWidget {
  final bool compact;

  const _TakeAttendanceButton({required this.compact});

  @override
  Widget build(BuildContext context) {
    final attCtrl = Get.find<AttendanceController>();
    return Obx(() => SizedBox(
          width: compact ? double.infinity : null,
          height: compact ? 52 : 42,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryCtaBg(context),
              foregroundColor: AppTheme.primaryCtaFg(context),
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: compact ? 22 : 20),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.how_to_reg_rounded, size: 19),
            label: Text(
              _takeAttendanceLabel(attCtrl.pendingLeaveRequests.length),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
            onPressed: () => Get.to(() => const AttendanceView()),
          ),
        ));
  }
}

// ---------------------------------------------------------------------------
// Modern Attendance Hero Panel
// - Circular percentage donut + color-tinted status tiles
// - Subtle footer metrics strip
// ---------------------------------------------------------------------------
class _TodayAttendanceCard extends StatelessWidget {
  const _TodayAttendanceCard();

  @override
  Widget build(BuildContext context) {
    final attCtrl = Get.find<AttendanceController>();
    final headline = AppTheme.headline(context);
    final footerBg = AppTheme.iconTileBg(context);
    final sem = context.semanticColors;
    final errColor = AppTheme.scheme(context).error;

    return Container(
      decoration: _enterprisePanel(context),
      clipBehavior: Clip.antiAlias,
      child: Obx(() {
        final present = attCtrl.presentCount;
        final absent = attCtrl.absentCount;
        final late = attCtrl.lateCount;
        final leave = attCtrl.leaveCount;
        final halfDay = attCtrl.halfDayCount;
        final unmarked = attCtrl.unmarkedCount;
        final cls = attCtrl.selectedClass.value?.name ?? 'Select class';
        final summary = attCtrl.currentMonthKpkSummary.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── One UI Header ───────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      cls,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: headline,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.iconTileBg(context),
                      foregroundColor: headline,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => showClassPickerSheet(context, attCtrl),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                    label: const Text(
                      'Switch',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            // ── Donut + Calm Dividerless 2x2 Stats ──────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  AnimatedAttendanceDonutChart(
                    key: ValueKey('${attCtrl.selectedClass.value?.id}_${attCtrl.selectedSection.value?.id}'),
                    present: present,
                    absent: absent,
                    lateCount: late,
                    leave: leave,
                    halfDay: halfDay,
                    unmarked: unmarked,
                    size: 94,
                    strokeWidth: 8.5,
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _statCell(context, 'Present', present, sem.success),
                            const SizedBox(width: 12),
                            _statCell(context, 'Absent', absent, errColor),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _statCell(context, 'Late', late, sem.warning),
                            const SizedBox(width: 12),
                            _statCell(context, 'Leave', leave + halfDay, sem.info),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Inset One UI Pill Footer Strip ──────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                decoration: BoxDecoration(
                  color: footerBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _footerMetric(
                        context,
                        Icons.wb_sunny_outlined,
                        '1st Time',
                        '${attCtrl.firstTimePresentCount}',
                      ),
                    ),
                    Expanded(
                      child: _footerMetric(
                        context,
                        Icons.nights_stay_outlined,
                        '2nd Time',
                        '${attCtrl.secondTimePresentCount}',
                      ),
                    ),
                    Expanded(
                      child: _footerMetric(
                        context,
                        Icons.calendar_month_outlined,
                        'Month Avg',
                        (summary?.averageAttendance ?? 0).toStringAsFixed(1),
                        highlight: true,
                      ),
                    ),
                    Expanded(
                      child: _footerMetric(
                        context,
                        Icons.trending_up_rounded,
                        'Month %',
                        '${(summary?.percentageAttendance ?? 0).toStringAsFixed(1)}%',
                        highlight: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _statCell(BuildContext context, String label, int value, Color color) {
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 19,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: headline,
                fontFeatures: _kTabular,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footerMetric(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    bool highlight = false,
  }) {
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: highlight ? brand : muted),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: highlight ? brand : headline,
            fontFeatures: _kTabular,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
        ),
      ],
    );
  }
}
// ---------------------------------------------------------------------------
// Management & Registers: Unified Swiss 2x3 Hairline-Divided Directory Panel
// ---------------------------------------------------------------------------
class _QuickAccessSection extends StatelessWidget {
  const _QuickAccessSection();

  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.find<AdminController>();
    final attCtrl = Get.find<AttendanceController>();
    final authCtrl = Get.find<AuthController>();

    return Obx(() {
      final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;
      final pendingCorrections = adminCtrl.correctionRequests.where((r) => r.status == 'pending').length;
      final summary = attCtrl.currentMonthKpkSummary.value;
      final monthPct = (summary?.percentageAttendance ?? 0).toStringAsFixed(0);

      final items = <_TileData>[
        _TileData(
          icon: Icons.groups_2_outlined,
          accent: const Color(0xFF2563EB),
          title: 'Students',
          subtitle: 'Roster & ID cards',
          count: '${attCtrl.schoolTotalActiveStudents.value}',
          onTap: () => Get.to(() => const StudentsListView()),
        ),
        _TileData(
          icon: Icons.class_outlined,
          accent: const Color(0xFF0D9488),
          title: 'Classes',
          subtitle: 'Sections & setup',
          count: '${attCtrl.classesList.length}',
          onTap: () async {
            await adminCtrl.loadAllAdminData();
            Get.to(() => const ClassesManagementSubPage());
          },
        ),
        _TileData(
          icon: Icons.badge_outlined,
          accent: const Color(0xFF7C3AED),
          title: 'Staff',
          subtitle: 'Faculty directory',
          count: adminCtrl.teachers.isEmpty ? '↗' : '${adminCtrl.teachers.length}',
          onTap: () async {
            await adminCtrl.loadAllAdminData();
            Get.to(() => const TeachersManagementSubPage());
          },
        ),
        _TileData(
          icon: Icons.insights_rounded,
          accent: const Color(0xFFD97706),
          title: 'Analytics',
          subtitle: 'Student insights',
          count: '$monthPct%',
          onTap: () => Get.to(() => const StudentInsightsView()),
        ),
      ];

      return Column(
        children: [
          if (isAdmin && pendingCorrections > 0) ...[
            _PendingBanner(
              count: pendingCorrections,
              onTap: () async {
                await adminCtrl.loadAllAdminData();
                Get.to(() => const ApprovalsAuditSubPage());
              },
            ),
            const SizedBox(height: 12),
          ],
          Builder(
            builder: (context) {
              final cols = Responsive.isMedium(context) ? 3 : 2;
              return Column(
                children: [
                  for (int i = 0; i < items.length; i += cols) ...[
                    if (i > 0) const SizedBox(height: 10),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int c = 0; c < cols; c++) ...[
                            if (c > 0) const SizedBox(width: 10),
                            Expanded(
                              child: (i + c < items.length)
                                  ? _DirectoryCell(data: items[i + c])
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      );
    });
  }
}

class _TileData {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String? count;
  final VoidCallback onTap;

  const _TileData({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
  });
}

class _DirectoryCell extends StatelessWidget {
  final _TileData data;

  const _DirectoryCell({required this.data});

  @override
  Widget build(BuildContext context) {
    final headline = AppTheme.headline(context);
    final isDark = AppTheme.isDark(context);

    final tintedBg = Color.alphaBlend(
      data.accent.withValues(alpha: isDark ? 0.11 : 0.055),
      AppTheme.surface(context),
    );

    return Container(
      decoration: BoxDecoration(
        color: tintedBg,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            data.onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: data.accent.withValues(alpha: isDark ? 0.22 : 0.12),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(data.icon, size: 21, color: data.accent),
                    ),
                    Text(
                      data.count ?? '↗',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: headline,
                        letterSpacing: -0.4,
                        fontFeatures: _kTabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: headline,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _PendingBanner({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sem = context.semanticColors;
    return Material(
      color: AppTheme.surface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_kRadius),
        side: BorderSide(color: AppTheme.bentoBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: sem.warning),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Icon(Icons.pending_actions_outlined, size: 18, color: sem.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          count == 1
                              ? '1 correction request awaiting approval'
                              : '$count correction requests awaiting approval',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.headline(context),
                          ),
                        ),
                      ),
                      Text(
                        'Review',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brand(context),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.brand(context)),
                    ],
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

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppTheme.scheme(context).onSurface,
              letterSpacing: -0.1,
            ),
      ),
    );
  }
}

/// Subscription renewal alert banner (auto-hides when >15 days remain)
class _SubscriptionRenewalSlot extends StatefulWidget {
  const _SubscriptionRenewalSlot();

  @override
  State<_SubscriptionRenewalSlot> createState() => _SubscriptionRenewalSlotState();
}

class _SubscriptionRenewalSlotState extends State<_SubscriptionRenewalSlot> {
  @override
  Widget build(BuildContext context) {
    final adminCtrl = Get.isRegistered<AdminController>() ? Get.find<AdminController>() : null;
    if (adminCtrl == null) {
      return SubscriptionRenewalBanner(
        schoolName: 'School',
        emisCode: 'EMIS',
        onActivated: () {
          if (mounted) setState(() {});
        },
      );
    }
    return Obx(() {
      final s = adminCtrl.school.value;
      final name = (s?.name.isNotEmpty ?? false) ? s!.name : 'School';
      final code = (s?.code.isNotEmpty ?? false) ? s!.code : 'EMIS';
      return SubscriptionRenewalBanner(
        schoolName: name,
        emisCode: code,
        onActivated: () {
          if (mounted) setState(() {});
        },
      );
    });
  }
}

/// Compact, non-blocking email verification notice
class _EmailVerificationBanner extends StatelessWidget {
  const _EmailVerificationBanner();

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();

    return Obx(() {
      final user = authCtrl.currentUser.value;
      final email = user?.email.trim() ?? '';
      if (user == null || email.isEmpty || authCtrl.isEmailVerified || !authCtrl.showVerificationBanner.value) {
        return const SizedBox.shrink();
      }

      return Container(
        margin: const EdgeInsets.only(bottom: _kGap),
        padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.mark_email_unread_outlined, size: 18, color: AppColors.primaryDark),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Verify your email',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                  ),
                  Text(
                    email,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
                minimumSize: const Size(0, 30),
                visualDensity: VisualDensity.compact,
                elevation: 0,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              onPressed: () {
                showGeneralDialog(
                  context: context,
                  barrierDismissible: true,
                  barrierLabel: 'Verify Email',
                  barrierColor: Colors.black.withValues(alpha: 0.45),
                  transitionDuration: const Duration(milliseconds: 260),
                  pageBuilder: (ctx, anim1, anim2) => _EmailVerificationDialog(
                    authCtrl: authCtrl,
                    email: user.email,
                  ),
                  transitionBuilder: (ctx, anim1, anim2, child) {
                    final curve = CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic);
                    return AnimatedBuilder(
                      animation: curve,
                      builder: (context, _) {
                        final blurVal = 8.0 * curve.value;
                        return BackdropFilter(
                          filter: ui.ImageFilter.blur(
                            sigmaX: blurVal > 0 ? blurVal : 0.001,
                            sigmaY: blurVal > 0 ? blurVal : 0.001,
                          ),
                          child: FadeTransition(
                            opacity: curve,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curve),
                              child: child,
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
              child: const Text('Verify'),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF6B7280)),
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints(),
              visualDensity: VisualDensity.compact,
              onPressed: authCtrl.dismissVerificationBanner,
              tooltip: 'Verify later',
            ),
          ],
        ),
      );
    });
  }
}

/// Modal dialog for verifying email via OTP
class _EmailVerificationDialog extends StatefulWidget {
  final AuthController authCtrl;
  final String email;

  const _EmailVerificationDialog({required this.authCtrl, required this.email});

  @override
  State<_EmailVerificationDialog> createState() => _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<_EmailVerificationDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _otpCtrl = TextEditingController();
  bool _isLoading = false;

  Timer? _timer;
  int _countdown = 60;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _dispatchVerificationEmail();
    _startTimer();
  }

  Future<void> _dispatchVerificationEmail() async {
    try {
      await widget.authCtrl.sendVerificationEmail();
    } catch (_) {}
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _countdown = 60;
      _canResend = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown > 1) {
        if (mounted) setState(() => _countdown--);
      } else {
        _timer?.cancel();
        if (mounted) setState(() => _canResend = true);
      }
    });
  }

  Future<void> _handleResend() async {
    _startTimer();
    try {
      final res = await widget.authCtrl.sendVerificationEmail();
      final msg = res['message']?.toString() ??
          'A fresh 6-digit verification code has been dispatched to ${widget.email}.';

      Get.snackbar(
        'Code Sent',
        msg,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFECFDF5),
        colorText: AppColors.primaryDark,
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

  @override
  void dispose() {
    _timer?.cancel();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = AppTheme.canvas(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return AlertDialog(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: const BoxDecoration(color: Color(0xFFECFDF5), shape: BoxShape.circle),
            child: const Icon(Icons.mark_email_read_outlined, color: AppColors.primaryDark, size: 20),
          ),
          const SizedBox(width: 10),
          Text('Verify Email', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: headline)),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the 6-digit code sent to\n${widget.email}',
                style: TextStyle(fontSize: 12.5, height: 1.45, color: muted),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8, color: headline),
                decoration: InputDecoration(
                  labelText: 'Verification code',
                  hintText: '• • • • • •',
                  counterText: '',
                  prefixIcon: const Icon(Icons.security_rounded, size: 20, color: AppColors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  isDense: true,
                ),
                validator: (v) {
                  if (v == null || v.trim().length != 6) {
                    return 'Please enter the complete 6-digit code';
                  }
                  return null;
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _canResend ? _handleResend : null,
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: Text(
                    _canResend ? 'Resend Code' : 'Resend in ${_countdown}s',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _canResend ? AppColors.primary : muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Later'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryCtaBg(context),
            foregroundColor: AppTheme.primaryCtaFg(context),
            elevation: 0,
            shape: const StadiumBorder(),
          ),
          onPressed: _isLoading
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() => _isLoading = true);
                  final ok = await widget.authCtrl.verifyEmailWithOtp(_otpCtrl.text);
                  if (mounted) setState(() => _isLoading = false);
                  if (ok && context.mounted) {
                    Navigator.pop(context);
                  }
                },
          child: _isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(color: AppTheme.primaryCtaFg(context), strokeWidth: 2),
                )
              : const Text('Confirm'),
        ),
      ],
    );
  }
}
