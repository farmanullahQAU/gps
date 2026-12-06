import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../auth/views/login_view.dart';
import '../parent_controller.dart';

/// Ultra-clean Editorial + 2x3 Bento Grid Parent Portal with Adaptive Light & Dark Theme support.
class ParentPortalView extends StatefulWidget {
  const ParentPortalView({super.key});

  @override
  State<ParentPortalView> createState() => _ParentPortalViewState();
}

class _ParentPortalViewState extends State<ParentPortalView> {
  // Status Accents (Mapped directly to AppColors single source of truth)
  static const Color _kGreen = AppColors.present;
  static const Color _kRed = AppColors.absent;
  static const Color _kAmber = AppColors.late;
  static const Color _kLeave = AppColors.leave;

  static const _kTabular = [ui.FontFeature.tabularFigures()];

  final ParentController _ctrl = Get.find<ParentController>();
  bool _isUrdu = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ctrl.refreshDashboard();
    });
  }

  String _t(String en, String ur) => _isUrdu ? ur : en;

  // ---------------------------------------------------------------------------
  // Status Helpers
  // ---------------------------------------------------------------------------
  Color _statusAccent(String status) {
    switch (status) {
      case 'present':
        return _kGreen;
      case 'absent':
        return _kRed;
      case 'late':
        return _kAmber;
      case 'approved_leave':
      case 'half_day':
        return _kLeave;
      default:
        return const Color(0xFF71717A);
    }
  }

  Color _statusPastel(String status) {
    switch (status) {
      case 'present':
        return const Color(0xFFDCFCE7);
      case 'absent':
        return const Color(0xFFFEE2E2);
      case 'late':
        return const Color(0xFFFEF3C7);
      case 'approved_leave':
      case 'half_day':
        return const Color(0xFFDBEAFE);
      default:
        return const Color(0xFFF4F4F5);
    }
  }

  String _statusHeadline(String status) {
    switch (status) {
      case 'present':
        return _t('Present in School Today', 'آج اسکول میں حاضر ہے');
      case 'absent':
        return _t('Marked Absent Today', 'آج غیر حاضر درج ہے');
      case 'late':
        return _t('Arrived Late Today', 'آج تاخیر سے آمد');
      case 'approved_leave':
        return _t('On Approved Leave', 'آج منظور شدہ رخصت پر');
      case 'half_day':
        return _t('Half-Day Attendance', 'آدھے دن کی حاضری');
      default:
        return _t('Attendance Not Marked Yet', 'ابھی آج کی حاضری نہیں لگی');
    }
  }

  String _statusShortLabel(String status) {
    switch (status) {
      case 'present':
        return _t('Present', 'حاضر');
      case 'absent':
        return _t('Absent', 'غیر حاضر');
      case 'late':
        return _t('Late', 'تاخیر');
      case 'approved_leave':
        return _t('On Leave', 'رخصت');
      case 'half_day':
        return _t('Half Day', 'آدھا دن');
      default:
        return _t('Pending', 'غیر درج');
    }
  }

  String _statusShortCode(String status) {
    switch (status) {
      case 'present':
        return 'P';
      case 'absent':
        return 'A';
      case 'late':
        return 'Lt';
      case 'approved_leave':
        return 'L';
      case 'half_day':
        return 'H';
      default:
        return '–';
    }
  }

  // ---------------------------------------------------------------------------
  // Main Build — Editorial Canvas + 2x3 Bento Grid + Pinned Pill CTA
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final themeCtrl = Get.find<ThemeController>();
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(context),
      child: Directionality(
        textDirection: _isUrdu ? ui.TextDirection.rtl : ui.TextDirection.ltr,
        child: Scaffold(
          backgroundColor: canvas,
          body: SafeArea(
            child: Obx(() {
              final profile = _ctrl.parentProfile.value;
              final kids = _ctrl.children;
              final child = _ctrl.activeChild;

              if (kids.isEmpty || child == null) {
                return _buildEmptyState(context);
              }

              final pct = child.monthPercentage.clamp(0, 100);
              final statusCol = _statusAccent(child.todayStatus);
              final statusBg = _statusPastel(child.todayStatus);
              final pendingLeaves = child.leaveRequests
                  .where((e) => (e['status'] ?? 'pending').toLowerCase() == 'pending')
                  .length;

              return Column(
                children: [
                  // 1. Minimalist Top Navigation Bar (Circular Soft Buttons + Child Pill + Theme Toggle)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                    child: Row(
                      children: [
                        _circleIconBtn(
                          context: context,
                          icon: Icons.person_outline_rounded,
                          onTap: () => _showAccountSheet(profile),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: kids.length > 1
                              ? _buildCompactChildSelector(context, kids)
                              : Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: bentoBg,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: bentoBorder),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.verified_rounded, size: 13, color: AppTheme.brand(context)),
                                          const SizedBox(width: 5),
                                          Text(
                                            _t('Parent Portal', 'والدین پورٹل'),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: headline,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(width: 6),
                        // 1-Tap Dark/Light Mode Toggle
                        _circleIconBtn(
                          context: context,
                          icon: themeCtrl.isDark.value ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            themeCtrl.toggleTheme();
                          },
                        ),
                        const SizedBox(width: 6),
                        // Language pill
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _isUrdu = !_isUrdu);
                          },
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: bentoBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: bentoBorder),
                            ),
                            child: Text(
                              _isUrdu ? 'EN' : 'اردو',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: headline,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _circleIconBtn(
                          context: context,
                          icon: Icons.refresh_rounded,
                          isLoading: _ctrl.isLoading.value,
                          onTap: _ctrl.refreshDashboard,
                        ),
                      ],
                    ),
                  ),

                  // 2. Scrollable Editorial Header + 2x3 Bento Grid
                  Expanded(
                    child: RefreshIndicator(
                      color: headline,
                      onRefresh: _ctrl.refreshDashboard,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        children: [
                          if (profile?.mustChangePassword == true) ...[
                            _buildPasswordStrip(),
                            const SizedBox(height: 12),
                          ],

                          // Progress Step Bar ("85% ━━━━━ Nov 2026")
                          Row(
                            children: [
                              Text(
                                '$pct%',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: headline,
                                  fontFeatures: _kTabular,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: pct / 100.0,
                                    minHeight: 4,
                                    backgroundColor: bentoBorder,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      pct >= 75 ? AppTheme.brand(context) : _kRed,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                DateFormat('MMM yyyy').format(DateTime.now()),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Editorial Student Profile + Today's Status Pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              color: statusCol,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _statusHeadline(child.todayStatus),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: statusCol,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      child.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: headline,
                                        letterSpacing: -0.6,
                                        height: 1.15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${child.className} (${child.sectionName}) • ${_t("Roll #", "رول نمبر ")}${child.rollNumber.isEmpty ? "-" : child.rollNumber} • ${child.schoolName}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: muted,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              StudentAvatar(
                                name: child.fullName,
                                photoUrl: child.photoUrl,
                                gender: child.gender,
                                radius: 26,
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          // 2x3 Bento Grid
                          // Row 1: Present & Absent
                          Row(
                            children: [
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.check_circle_outline_rounded,
                                  iconColor: _kGreen,
                                  badgeText: '${child.monthPresent}',
                                  badgeColor: _kGreen,
                                  title: _t('Present', 'حاضر دن'),
                                  subtitle: _t('Days attended', 'اس ماہ کی حاضری'),
                                  onTap: () => _showAttendanceHistorySheet(child, initialFilter: 'present'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.highlight_off_rounded,
                                  iconColor: _kRed,
                                  badgeText: '${child.monthAbsent}',
                                  badgeColor: child.monthAbsent > 0 ? _kRed : muted,
                                  title: _t('Absent', 'غیر حاضر'),
                                  subtitle: _t('Days missed', 'اس ماہ غیر حاضری'),
                                  onTap: () => _showAttendanceHistorySheet(child, initialFilter: 'absent'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Row 2: Leave & Late
                          Row(
                            children: [
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.event_available_outlined,
                                  iconColor: _kLeave,
                                  badgeText: '${child.monthLeave}',
                                  badgeColor: _kLeave,
                                  title: _t('On Leave', 'منظور رخصت'),
                                  subtitle: _t('Approved leaves', 'منظور شدہ چھٹیاں'),
                                  onTap: () => _showAttendanceHistorySheet(child, initialFilter: 'leave'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.schedule_rounded,
                                  iconColor: _kAmber,
                                  badgeText: '${child.monthLate}',
                                  badgeColor: child.monthLate > 0 ? _kAmber : muted,
                                  title: _t('Late Arrivals', 'تاخیر سے آمد'),
                                  subtitle: _t('After assembly', 'اسمبلی کے بعد آمد'),
                                  onTap: () => _showAttendanceHistorySheet(child, initialFilter: 'leave'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Row 3: Attendance Log & Leave Applications
                          Row(
                            children: [
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.calendar_month_rounded,
                                  iconColor: headline,
                                  badgeText: '${child.recentAttendance.length}d',
                                  badgeColor: headline,
                                  isActionTile: true,
                                  title: _t('Daily Log', 'حاضری ریکارڈ'),
                                  subtitle: _t('View 30-day history', 'مکمل ریکارڈ دیکھیں'),
                                  onTap: () => _showAttendanceHistorySheet(child),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _bentoCard(
                                  context: context,
                                  icon: Icons.mail_outline_rounded,
                                  iconColor: AppTheme.brand(context),
                                  badgeText: pendingLeaves > 0
                                      ? '$pendingLeaves'
                                      : '${child.leaveRequests.length}',
                                  badgeColor: pendingLeaves > 0 ? _kAmber : AppTheme.brand(context),
                                  isActionTile: true,
                                  title: _t('Leave Status', 'درخواستیں'),
                                  subtitle: pendingLeaves > 0
                                      ? _t('$pendingLeaves pending review', '$pendingLeaves زیرِ غور')
                                      : _t('Teacher approvals', 'ٹیچر کی منظوری'),
                                  onTap: () => _showLeaveTrackerSheet(child),
                                ),
                              ),
                            ],
                          ),

                          // Compact 7-Day Capsule Strip
                          if (child.recentAttendance.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            GestureDetector(
                              onTap: () => _showAttendanceHistorySheet(child),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: bentoBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: bentoBorder),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      _t('Last 7 Days', 'گزشتہ 7 دن'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: headline,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: child.recentAttendance
                                            .take(7)
                                            .toList()
                                            .reversed
                                            .map((rec) {
                                          final st = rec['status'] ?? '';
                                          final col = _statusAccent(st);
                                          return Container(
                                            width: 24,
                                            height: 24,
                                            margin: const EdgeInsets.only(left: 5),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: AppTheme.iconTileBg(context),
                                              shape: BoxShape.circle,
                                              border: Border.all(color: col.withValues(alpha: 0.4)),
                                            ),
                                            child: Text(
                                              _statusShortCode(st),
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w900,
                                                color: col,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // 3. Pinned Pill-Shaped Primary CTA
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryCtaBg(context),
                              foregroundColor: AppTheme.primaryCtaFg(context),
                              elevation: 0,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => _showApplyLeaveSheet(child),
                            child: Text(
                              _t('Apply for Leave', 'رخصت کی درخواست دیں'),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _showAttendanceHistorySheet(child),
                          child: Text(
                            _t('View Full Attendance History', 'حاضری کا مکمل ریکارڈ دیکھیں'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: headline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _bentoCard({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String badgeText,
    required Color badgeColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isActionTile = false,
  }) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final iconTileBg = AppTheme.iconTileBg(context);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        height: 108,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bentoBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: bentoBorder, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconTileBg,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: isActionTile ? AppTheme.brand(context) : iconTileBg,
                    borderRadius: BorderRadius.circular(20),
                    border: isActionTile ? null : Border.all(color: bentoBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isActionTile ? Colors.white : badgeColor,
                          fontFeatures: _kTabular,
                        ),
                      ),
                      if (isActionTile) ...[
                        const SizedBox(width: 2),
                        const Icon(Icons.arrow_outward_rounded, size: 11, color: Colors.white),
                      ],
                    ],
                  ),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: headline,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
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

  Widget _circleIconBtn({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);

    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bentoBg,
          shape: BoxShape.circle,
          border: Border.all(color: bentoBorder),
        ),
        child: isLoading
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(color: headline, strokeWidth: 1.8),
              )
            : Icon(icon, size: 17, color: headline),
      ),
    );
  }

  Widget _buildCompactChildSelector(BuildContext context, List<ParentChildModel> kids) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final ctaBg = AppTheme.primaryCtaBg(context);
    final ctaFg = AppTheme.primaryCtaFg(context);

    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kids.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (ctx, i) {
          final k = kids[i];
          final active = i == _ctrl.selectedChildIndex.value;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              _ctrl.selectedChildIndex.value = i;
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? ctaBg : bentoBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? ctaBg : bentoBorder),
              ),
              child: Text(
                k.fullName.split(' ').first,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active ? ctaFg : headline,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPasswordStrip() {
    return GestureDetector(
      onTap: _showChangePasswordDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.shield_outlined, size: 15, color: Color(0xFF92400E)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _t('Tap to set your personal password', 'اپنا ذاتی پاس ورڈ مقرر کرنے کے لیے ٹیپ کریں'),
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFF92400E)),
          ],
        ),
      ),
    );
  }

  void _showAttendanceHistorySheet(ParentChildModel child, {String initialFilter = 'all'}) {
    String filter = initialFilter;
    final canvas = AppTheme.canvas(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) {
          final all = child.recentAttendance;
          final filtered = all.where((r) {
            final s = r['status'] ?? '';
            if (filter == 'present') return s == 'present';
            if (filter == 'absent') return s == 'absent';
            if (filter == 'leave') return s == 'approved_leave' || s == 'half_day' || s == 'late';
            return true;
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('Attendance History', 'حاضری کا ریکارڈ'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: headline,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${child.fullName} • ${child.className}',
                    style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _sheetFilterPill(
                            context, _t('All', 'تمام'), filter == 'all', () => setModal(() => filter = 'all')),
                        const SizedBox(width: 8),
                        _sheetFilterPill(context, _t('Present', 'حاضر'), filter == 'present',
                            () => setModal(() => filter = 'present')),
                        const SizedBox(width: 8),
                        _sheetFilterPill(context, _t('Absent', 'غیر حاضر'), filter == 'absent',
                            () => setModal(() => filter = 'absent')),
                        const SizedBox(width: 8),
                        _sheetFilterPill(context, _t('Leave / Late', 'رخصت / تاخیر'), filter == 'leave',
                            () => setModal(() => filter = 'leave')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              _t('No records for this filter.', 'کوئی ریکارڈ موجود نہیں۔'),
                              style: TextStyle(fontSize: 13, color: muted),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => Divider(height: 1, color: bentoBorder),
                            itemBuilder: (_, i) {
                              final rec = filtered[i];
                              final dt = DateTime.tryParse(rec['date'] ?? '');
                              final st = rec['status'] ?? '';
                              final remarks = rec['remarks'] ?? '';
                              final col = _statusAccent(st);
                              final bg = _statusPastel(st);

                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            dt != null
                                                ? DateFormat('EEEE, d MMM yyyy').format(dt)
                                                : (rec['date'] ?? ''),
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: headline,
                                            ),
                                          ),
                                          if (remarks.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              remarks,
                                              style: TextStyle(fontSize: 11.5, color: muted),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        _statusShortLabel(st),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: col,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheetFilterPill(BuildContext context, String label, bool active, VoidCallback onTap) {
    final bentoBg = AppTheme.bentoBg(context);
    final headline = AppTheme.headline(context);
    final ctaBg = AppTheme.primaryCtaBg(context);
    final ctaFg = AppTheme.primaryCtaFg(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? ctaBg : bentoBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? ctaFg : headline,
          ),
        ),
      ),
    );
  }

  void _showLeaveTrackerSheet(ParentChildModel child) {
    final leaves = child.leaveRequests;
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('Leave Applications', 'رخصت کی درخواستیں'),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: headline,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        _t('Reviewed by Class Teacher', 'کلاس ٹیچر کی منظوری'),
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryCtaBg(context),
                      foregroundColor: AppTheme.primaryCtaFg(context),
                      elevation: 0,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      _t('New', 'نئی درخواست'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showApplyLeaveSheet(child);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: leaves.isEmpty
                    ? Center(
                        child: Text(
                          _t('No leave applications submitted yet.', 'ابھی کوئی رخصت کی درخواست نہیں بھیجی گئی۔'),
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        itemCount: leaves.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final lr = leaves[i];
                          final st = (lr['status'] ?? 'pending').toLowerCase();
                          final from = lr['fromDate'] ?? '';
                          final to = lr['toDate'] ?? from;
                          final reviewer = (lr['reviewerName'] ?? '').trim();
                          final remarks = (lr['reviewerRemarks'] ?? '').trim();

                          final (Color col, Color bg, String label) = switch (st) {
                            'approved' => (_kGreen, const Color(0xFFDCFCE7), _t('Approved', 'منظور شدہ')),
                            'rejected' => (_kRed, const Color(0xFFFEE2E2), _t('Rejected', 'مسترد')),
                            _ => (_kAmber, const Color(0xFFFEF3C7), _t('Pending', 'زیرِ غور')),
                          };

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
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        lr['reason'] ?? _t('Leave Request', 'درخواستِ رخصت'),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: headline,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: col),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  from == to ? from : '$from → $to',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
                                ),
                                if (st != 'pending' && (reviewer.isNotEmpty || remarks.isNotEmpty)) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    [
                                      if (reviewer.isNotEmpty) '${_t("Teacher", "ٹیچر")}: $reviewer',
                                      if (remarks.isNotEmpty) remarks,
                                    ].join(' • '),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: headline),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showApplyLeaveSheet(ParentChildModel child) {
    DateTime fromDate = DateTime.now();
    DateTime toDate = DateTime.now();
    final reasonCtrl = TextEditingController();
    bool submitting = false;

    final reasons = _isUrdu
        ? ['بخار / بیماری', 'ڈاکٹر سے معائنہ', 'خاندانی تقریب', 'ضروری کام']
        : ['Sick / Fever', 'Doctor Visit', 'Family Event', 'Urgent Work'];

    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final headline = AppTheme.headline(context);
    final ctaBg = AppTheme.primaryCtaBg(context);
    final ctaFg = AppTheme.primaryCtaFg(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) {
          final days = toDate.difference(fromDate).inDays + 1;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _t('Apply for Leave', 'رخصت کی درخواست'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: headline,
                        letterSpacing: -0.4,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: bentoBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _isUrdu ? '$days دن' : '$days ${days == 1 ? "Day" : "Days"}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: headline),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _dateTile(
                        context: context,
                        label: _t('From', 'شروع'),
                        date: fromDate,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: fromDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 3)),
                            lastDate: DateTime.now().add(const Duration(days: 60)),
                          );
                          if (picked != null) {
                            setModal(() {
                              fromDate = picked;
                              if (toDate.isBefore(fromDate)) toDate = fromDate;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dateTile(
                        context: context,
                        label: _t('To', 'اختتام'),
                        date: toDate,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: toDate,
                            firstDate: fromDate,
                            lastDate: DateTime.now().add(const Duration(days: 60)),
                          );
                          if (picked != null) {
                            setModal(() => toDate = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: reasons.map((r) {
                    final active = reasonCtrl.text == r;
                    return GestureDetector(
                      onTap: () => setModal(() => reasonCtrl.text = r),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: active ? ctaBg : bentoBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          r,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active ? ctaFg : headline,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  style: TextStyle(fontSize: 13.5, color: headline),
                  decoration: InputDecoration(
                    hintText: _t('Write reason for class teacher...', 'کلاس ٹیچر کے لیے وجہ لکھیں...'),
                    filled: true,
                    fillColor: bentoBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ctaBg,
                      foregroundColor: ctaFg,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                            if (reasonCtrl.text.trim().isEmpty) {
                              Get.snackbar(
                                _t('Reason Required', 'وجہ درج کریں'),
                                _t('Please select or type a reason.', 'براہ کرم وجہ منتخب کریں۔'),
                              );
                              return;
                            }
                            setModal(() => submitting = true);
                            final ok = await _ctrl.submitLeaveRequest(
                              studentId: child.id,
                              fromDate: DateFormat('yyyy-MM-dd').format(fromDate),
                              toDate: DateFormat('yyyy-MM-dd').format(toDate),
                              reason: reasonCtrl.text.trim(),
                            );
                            setModal(() => submitting = false);
                            if (ok && ctx.mounted) Navigator.pop(ctx);
                          },
                    child: Text(
                      submitting
                          ? _t('Submitting...', 'بھیجا جا رہا ہے...')
                          : _t('Submit Leave Application', 'درخواست جمع کریں'),
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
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

  Widget _dateTile({
    required BuildContext context,
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bentoBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: bentoBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted)),
            const SizedBox(height: 2),
            Text(
              DateFormat('d MMM yyyy').format(date),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: headline),
            ),
          ],
        ),
      ),
    );
  }

  void _showAccountSheet(ParentProfileModel? p) {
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
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p?.name ?? _t('Parent Account', 'والدین اکاؤنٹ'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
              ),
              if (p != null) ...[
                const SizedBox(height: 2),
                Text('CNIC: ${p.cnic}', style: TextStyle(fontSize: 12.5, color: muted)),
              ],
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: bentoBg,
                leading: Icon(Icons.lock_outline_rounded, color: headline),
                title: Text(
                  _t('Change Password', 'پاس ورڈ تبدیل کریں'),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: headline),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showChangePasswordDialog();
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: const Color(0xFFFEE2E2),
                leading: const Icon(Icons.logout_rounded, color: _kRed),
                title: Text(
                  _t('Sign Out', 'لاگ آؤٹ کریں'),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: _kRed),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _ctrl.logout();
                  Get.offAll(() => const LoginView());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool saving = false;
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final headline = AppTheme.headline(context);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) => AlertDialog(
          backgroundColor: canvas,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            _t('Change Password', 'پاس ورڈ تبدیل کریں'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: headline),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: passCtrl,
                obscureText: true,
                style: TextStyle(color: headline),
                decoration: InputDecoration(
                  labelText: _t('New Password', 'نیا پاس ورڈ'),
                  filled: true,
                  fillColor: bentoBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                obscureText: true,
                style: TextStyle(color: headline),
                decoration: InputDecoration(
                  labelText: _t('Confirm Password', 'پاس ورڈ کی تصدیق'),
                  filled: true,
                  fillColor: bentoBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: Text(_t('Cancel', 'منسوخ')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryCtaBg(context),
                foregroundColor: AppTheme.primaryCtaFg(context),
                shape: const StadiumBorder(),
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (passCtrl.text.trim().length < 6) {
                        Get.snackbar(_t('Too Short', 'پاس ورڈ چھوٹا ہے'),
                            _t('At least 6 characters required.', 'کم از کم 6 حروف درج کریں۔'));
                        return;
                      }
                      if (passCtrl.text.trim() != confirmCtrl.text.trim()) {
                        Get.snackbar(_t('Mismatch', 'پاس ورڈ مختلف ہیں'),
                            _t('Passwords do not match.', 'دونوں پاس ورڈ ایک جیسے ہونے چاہئیں۔'));
                        return;
                      }
                      setModal(() => saving = true);
                      final ok = await _ctrl.changePassword(passCtrl.text.trim());
                      setModal(() => saving = false);
                      if (ok && ctx.mounted) Navigator.pop(ctx);
                    },
              child: Text(saving ? _t('Saving...', 'محفوظ...') : _t('Save', 'محفوظ کریں')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.family_restroom_rounded, size: 42, color: muted),
            const SizedBox(height: 12),
            Text(
              _t('No Linked Children Found', 'کوئی طالب علم منسلک نہیں'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
            ),
            const SizedBox(height: 6),
            Text(
              _t(
                'Ask your school teacher to add your Father/Guardian CNIC to your child\'s profile.',
                'براہ کرم اسکول ٹیچر سے کہیں کہ طالب علم کے ریکارڈ میں آپ کا شناختی کارڈ نمبر درج کریں۔',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
