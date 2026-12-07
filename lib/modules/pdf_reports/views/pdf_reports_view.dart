import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/kpk_register_helper.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/student_picker_sheet.dart';
import '../../attendance/attendance_controller.dart';
import '../../students/views/enroll_student_view.dart';
import '../pdf_generator_service.dart';
import '../pdf_reports_controller.dart';
import 'dakhil_kharij_register_view.dart';
import 'monthly_goshwara_view.dart';
import 'school_leaving_certificate_view.dart';

const _kTabular = [ui.FontFeature.tabularFigures()];

/// Swiss/Editorial & Material 3 Adaptive Reports Hub.
class PdfReportsView extends StatelessWidget {
  const PdfReportsView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PdfReportsController>();
    final attendanceCtrl = Get.find<AttendanceController>();
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    final bgColor = AppTheme.canvas(context);
    final cardColor = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final gutter = Responsive.pagePadding(context);

    return Scaffold(
      backgroundColor: bgColor,
      body: AdaptiveContentContainer(
        child: Obx(() {
          final isLoading = attendanceCtrl.isLoading.value;
          final hasStudents = attendanceCtrl.studentsList.isNotEmpty ||
              controller.sectionPeriodStudentCount.value > 0;
          final cls = attendanceCtrl.selectedClass.value?.name ?? 'Select class';
          final sec = attendanceCtrl.selectedSection.value?.name;
          final badge = sec == null ? cls : '$cls • Section $sec';

          if (!isLoading && !hasStudents) {
            return AppEmptyState(
              icon: Icons.assignment_late_outlined,
              badgeText: badge,
              title: 'No Students in $cls',
              message:
                  'There are no students enrolled in this class yet. Switch to another class or enroll students to generate registers, monthly matrices, and certificates.',
              primaryActionLabel: 'Switch Class',
              primaryActionIcon: Icons.swap_horiz_rounded,
              onPrimaryAction: () => showClassPickerSheet(context, attendanceCtrl),
              secondaryActionLabel: 'Enroll Student',
              secondaryActionIcon: Icons.person_add_alt_1_rounded,
              onSecondaryAction: () => Get.to(() => const EnrollStudentView()),
            );
          }

          return Column(
            children: [
              // 1. Unified Samsung One UI 24px Squircle Class & Period Control Card
              Padding(
                padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 4),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Obx(() {
                    final active = controller.selectedPreset.value;
                    final periodRange = controller.periodFormattedRange;
                    final summary = controller.reportPeriodSummary.value;
                    final students = attendanceCtrl.studentsList;
                    final totalRoll = summary?.studentsAtEndOfMonth ?? students.length;
                    final workDays = summary?.workingDays ?? 0;
                    final avgPct = (summary?.percentageAttendance ?? 0).clamp(0.0, 100.0);
                    final brand = AppTheme.brand(context);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cls,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.35,
                                  color: headline,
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
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                showClassPickerSheet(context, attendanceCtrl);
                              },
                              icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                              label: const Text(
                                'Switch',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _periodSegment(
                                  context: context,
                                  label: 'Today',
                                  isSelected: active == 'today',
                                  onTap: () => controller.setPreset('today'),
                                ),
                                const SizedBox(width: 6),
                                _periodSegment(
                                  context: context,
                                  label: 'This Month',
                                  isSelected: active == 'this_month',
                                  onTap: () => controller.setPreset('this_month'),
                                ),
                                const SizedBox(width: 6),
                                _periodSegment(
                                  context: context,
                                  label: 'Last Month',
                                  isSelected: active == 'last_month',
                                  onTap: () => controller.setPreset('last_month'),
                                ),
                                const SizedBox(width: 6),
                                _periodSegment(
                                  context: context,
                                  label: 'Pick Month',
                                  icon: Icons.calendar_view_month_rounded,
                                  isSelected: active == 'pick_month',
                                  onTap: () => _showMonthPickerSheet(context, controller),
                                ),
                                const SizedBox(width: 6),
                                _periodSegment(
                                  context: context,
                                  icon: Icons.calendar_month_rounded,
                                  isSelected: active == 'custom',
                                  tooltip: 'Custom Date Range',
                                  onTap: () => _pickCustomRange(context, controller),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.stepPreviousDay();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Icon(Icons.chevron_left_rounded, size: 18, color: headline),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () => _pickCustomRange(context, controller),
                                    child: Row(
                                      children: [
                                        Icon(Icons.event_rounded, size: 13.5, color: brand),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            periodRange,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: headline,
                                              fontFeatures: _kTabular,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandSoftBg(context),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$workDays d • $totalRoll (${avgPct.toStringAsFixed(0)}%)',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: brand,
                                      fontFeatures: _kTabular,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.stepNextDay();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Icon(Icons.chevron_right_rounded, size: 18, color: headline),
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

                  // Scrollable 2x3 Selectable Report Format Grid
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 2, bottom: 10),
                          child: Text(
                            'SELECT REPORT FORMAT',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: muted,
                            ),
                          ),
                        ),

                        // 2x3 Selectable Bento Grid
                        Obx(() {
                          final selected = controller.selectedReportType.value;
                          return Column(
                            children: [
                              // Row 1: Monthly Matrix & KPK Register
                              Row(
                                children: [
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.calendar_view_month_rounded,
                                      iconColor: AppColors.present,
                                      title: 'Monthly Matrix',
                                      isSelected: selected == ReportType.monthlyMatrix,
                                      onTap: () => controller.selectedReportType.value = ReportType.monthlyMatrix,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.assignment_outlined,
                                      iconColor: AppTheme.brand(context),
                                      title: 'Class Register',
                                      isSelected: selected == ReportType.classRegister,
                                      onTap: () => controller.selectedReportType.value = ReportType.classRegister,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Row 2: Student Transcript & School Summary
                              Row(
                                children: [
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.badge_outlined,
                                      iconColor: const Color(0xFF0D9488),
                                      title: 'Transcript',
                                      isSelected: selected == ReportType.individualStudent,
                                      onTap: () => controller.selectedReportType.value = ReportType.individualStudent,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.domain_verification_outlined,
                                      iconColor: const Color(0xFF7C3AED),
                                      title: 'School Summary',
                                      isSelected: selected == ReportType.administrativeSummary,
                                      onTap: () => controller.selectedReportType.value = ReportType.administrativeSummary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Row 3: Official Returns & Certificates (Goshwara & SLC)
                              Row(
                                children: [
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.assignment_turned_in_outlined,
                                      iconColor: const Color(0xFF0F766E),
                                      title: 'Monthly Goshwara',
                                      isSelected: false,
                                      isLauncher: true,
                                      onTap: () => Get.to(() => const MonthlyGoshwaraView()),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _selectableBentoCard(
                                      context: context,
                                      icon: Icons.workspace_premium_outlined,
                                      iconColor: const Color(0xFFB45309),
                                      title: 'Leaving Cert (SLC)',
                                      isSelected: false,
                                      isLauncher: true,
                                      onTap: () => Get.to(() => const SchoolLeavingCertificateView()),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Row 4: Permanent School-Wide Dakhil Kharij
                              _selectableBentoCard(
                                context: context,
                                icon: Icons.menu_book_rounded,
                                iconColor: const Color(0xFF1D4ED8),
                                title: 'Dakhil Kharij',
                                subtitle: '',
                                isSelected: false,
                                isLauncher: true,
                                onTap: () => Get.to(() => const DakhilKharijRegisterView()),
                              ),
                            ],
                          );
                        }),

                        // Student Selector (only when Individual Student Report is selected)
                        Obx(() {
                          if (controller.selectedReportType.value != ReportType.individualStudent) {
                            return const SizedBox.shrink();
                          }
                          final students = attendanceCtrl.studentsList;
                          final currentSel = controller.selectedStudent.value ?? students.firstOrNull;
                          final selectedClassName = attendanceCtrl.selectedClass.value?.name;

                          return Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: StudentSelectorCard(
                              students: students,
                              selectedStudent: currentSel,
                              className: selectedClassName,
                              onClassTap: () => showClassPickerSheet(context, attendanceCtrl),
                              onStudentSelected: (st) {
                                controller.selectedStudent.value = st;
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // Pinned Pill-Shaped Primary CTA + Secondary Actions
                  Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      border: Border(top: BorderSide(color: borderColor, width: 1)),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Obx(() {
                      final isGenerating = controller.isGenerating.value;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 48,
                                height: 48,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    side: BorderSide(color: borderColor),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    foregroundColor: headline,
                                  ),
                                  onPressed: isGenerating ? null : () => controller.previewPdf(),
                                  child: const Icon(Icons.visibility_outlined, size: 20),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryCtaBg(context),
                                      foregroundColor: AppTheme.primaryCtaFg(context),
                                      elevation: 0,
                                      shape: const StadiumBorder(),
                                    ),
                                    icon: isGenerating
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              color: AppTheme.primaryCtaFg(context),
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                                    label: Text(
                                      isGenerating ? 'Generating...' : 'Export PDF',
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                    onPressed: isGenerating ? null : () => controller.exportPdf(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    }),
                  ),
                ],
              );
            }),
          ),
    );
  }

  Widget _selectableBentoCard({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required bool isSelected,
    required VoidCallback onTap,
    bool isLauncher = false,
  }) {
    final isDark = AppTheme.isDark(context);
    final cardColor = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    final tintedCardColor = Color.alphaBlend(
      iconColor.withValues(alpha: isDark ? 0.11 : 0.055),
      cardColor,
    );

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: tintedCardColor,
          borderRadius: BorderRadius.circular(20),
          border: isSelected ? Border.all(color: brand, width: 1.8) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                if (isLauncher)
                  Icon(Icons.arrow_outward_rounded, size: 18, color: muted)
                else if (isSelected)
                  Icon(Icons.check_circle_rounded, size: 22, color: brand)
                else
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor, width: 1.5),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: headline,
                letterSpacing: -0.2,
                height: 1.2,
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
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
          ],
        ),
      ),
    );
  }

  Widget _periodSegment({
    required BuildContext context,
    String? label,
    IconData? icon,
    String? tooltip,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final headline = AppTheme.headline(context);
    final bgColor = AppTheme.canvas(context);
    final borderColor = AppTheme.bentoBorder(context);
    final brand = AppTheme.brand(context);
    final onBrand = AppTheme.primaryCtaFg(context);

    final widget = GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: label != null ? 12 : 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? brand : bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? brand : borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Icon(icon, size: 14.5, color: isSelected ? onBrand : brand),
            if (icon != null && label != null)
              const SizedBox(width: 5),
            if (label != null)
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? onBrand : headline,
                ),
              ),
          ],
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: widget);
    }
    return widget;
  }

  Future<void> _pickCustomRange(BuildContext context, PdfReportsController controller) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: controller.startDate.value,
        end: controller.endDate.value.isBefore(controller.startDate.value)
            ? controller.startDate.value
            : controller.endDate.value,
      ),
    );
    if (picked != null) {
      controller.selectedPreset.value = 'custom';
      controller.startDate.value = picked.start;
      controller.endDate.value = picked.end;
      controller.refreshReportPeriodSummary();
    }
  }

  void _showMonthPickerSheet(BuildContext context, PdfReportsController controller) {
    int selectedYear = controller.startDate.value.year;
    final activeMonth = controller.startDate.value.month;
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final canvas = AppTheme.canvas(context);
    final bentoBg = AppTheme.bentoBg(context);
    final bentoBorder = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final ctaBg = AppTheme.primaryCtaBg(context);
    final ctaFg = AppTheme.primaryCtaFg(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Month',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: headline),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.chevron_left_rounded, color: headline),
                        onPressed: () => setSheet(() => selectedYear--),
                      ),
                      Text(
                        '$selectedYear',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: headline),
                      ),
                      IconButton(
                        icon: Icon(Icons.chevron_right_rounded, color: headline),
                        onPressed: () => setSheet(() => selectedYear++),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.8,
                ),
                itemCount: 12,
                itemBuilder: (context, i) {
                  final m = i + 1;
                  final days = KpkMonthlySummary.daysInMonth(selectedYear, m);
                  final isCurrentSel = selectedYear == controller.startDate.value.year && m == activeMonth;
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      controller.selectMonth(selectedYear, m);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isCurrentSel ? ctaBg : bentoBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isCurrentSel ? ctaBg : bentoBorder,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            monthNames[i],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isCurrentSel ? ctaFg : headline,
                            ),
                          ),
                          Text(
                            '${days}d',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isCurrentSel ? ctaFg.withValues(alpha: 0.7) : muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
