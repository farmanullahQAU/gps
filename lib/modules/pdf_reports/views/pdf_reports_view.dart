import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/kpk_register_helper.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/student_picker_sheet.dart';
import '../pdf_generator_service.dart';
import '../pdf_reports_controller.dart';
import '../../attendance/attendance_controller.dart';
import 'monthly_goshwara_view.dart';
import 'school_leaving_certificate_view.dart';

/// Clean, precise, production-ready Reports & Certificates View.
class PdfReportsView extends StatelessWidget {
  const PdfReportsView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PdfReportsController>();
    final attendanceCtrl = Get.find<AttendanceController>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'pdf_reports'.tr,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          // 1. Clean Filter Bar (Class + Period + Quick Presets)
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(() {
                  final selectedCls = attendanceCtrl.selectedClass.value;
                  final cls = selectedCls?.name ?? 'Select Class';
                  final periodRange = controller.periodFormattedRange;

                  return Row(
                    children: [
                      // Class Selector Pill
                      InkWell(
                        onTap: () => showClassPickerSheet(context, attendanceCtrl),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.class_outlined, size: 16, color: AppColors.primaryDark),
                              const SizedBox(width: 6),
                              Text(
                                cls,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.primaryDark),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Period Stepper
                      Expanded(
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              InkWell(
                                borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                                onTap: () => controller.stepPreviousDay(),
                                child: const SizedBox(
                                  width: 32,
                                  height: 40,
                                  child: Icon(Icons.chevron_left_rounded, size: 20, color: AppColors.textSecondary),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () => _pickCustomRange(context, controller),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_rounded,
                                        size: 13,
                                        color: AppColors.primaryDark,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          periodRange,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              InkWell(
                                borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                                onTap: () => controller.stepNextDay(),
                                child: const SizedBox(
                                  width: 32,
                                  height: 40,
                                  child: Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 10),

                // Period Presets
                Obx(() {
                  final active = controller.selectedPreset.value;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _presetChip('Today', active == 'today', () => controller.setPreset('today')),
                        const SizedBox(width: 6),
                        _presetChip('This Month', active == 'this_month', () => controller.setPreset('this_month')),
                        const SizedBox(width: 6),
                        _presetChip('Last Month', active == 'last_month', () => controller.setPreset('last_month')),
                        const SizedBox(width: 6),
                        _presetChip('Pick Month', active == 'pick_month', () => _showMonthPickerSheet(context, controller)),
                        const SizedBox(width: 6),
                        _presetChip('Full Session', active == 'full_period', () => controller.setPreset('full_period')),
                        const SizedBox(width: 6),
                        _presetChip('Custom', active == 'custom', () => _pickCustomRange(context, controller)),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          // 2. Clean Report Templates & Quick Forms
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
              children: [
                // Quick Forms Row (Monthly Goshwara & Leaving Certificate)
                Row(
                  children: [
                    Expanded(
                      child: _quickFormTile(
                        title: 'Monthly Goshwara',
                        urdu: 'ماہانہ گوشوارہ',
                        icon: Icons.table_chart_rounded,
                        color: const Color(0xFF0F5132),
                        onTap: () => Get.to(() => const MonthlyGoshwaraView()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _quickFormTile(
                        title: 'Leaving Certificate',
                        urdu: 'سرٹیفکیٹ داخل خارج',
                        icon: Icons.workspace_premium_rounded,
                        color: const Color(0xFF047857),
                        onTap: () => Get.to(() => const SchoolLeavingCertificateView()),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                const Padding(
                  padding: EdgeInsets.only(left: 2, bottom: 10),
                  child: Text(
                    'REPORT TEMPLATES',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),

                // Clean 2-Column Grid of Report Formats
                Obx(() {
                  final selected = controller.selectedReportType.value;
                  return GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.55,
                    children: [
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.monthlyMatrix,
                        title: 'Monthly Grid',
                        tag: '28–31 Days',
                        icon: Icons.calendar_view_month_rounded,
                        accent: const Color(0xFF059669),
                        isSelected: selected == ReportType.monthlyMatrix,
                      ),
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.classRegister,
                        title: 'Class Register',
                        tag: '2 Sessions',
                        icon: Icons.assignment_rounded,
                        accent: const Color(0xFF4338CA),
                        isSelected: selected == ReportType.classRegister,
                      ),
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.dailySheet,
                        title: 'Daily Sheet',
                        tag: 'Single Day',
                        icon: Icons.fact_check_rounded,
                        accent: const Color(0xFFD97706),
                        isSelected: selected == ReportType.dailySheet,
                      ),
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.individualStudent,
                        title: 'Student Report',
                        tag: 'Individual',
                        icon: Icons.badge_rounded,
                        accent: const Color(0xFF0D9488),
                        isSelected: selected == ReportType.individualStudent,
                      ),
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.monthlyGoshwara,
                        title: 'School Goshwara',
                        tag: 'Monthly Return',
                        icon: Icons.table_view_rounded,
                        accent: const Color(0xFF0F5132),
                        isSelected: selected == ReportType.monthlyGoshwara,
                      ),
                      _templateGridTile(
                        controller: controller,
                        type: ReportType.administrativeSummary,
                        title: 'All-Class Summary',
                        tag: 'School Overview',
                        icon: Icons.domain_verification_rounded,
                        accent: const Color(0xFF7C3AED),
                        isSelected: selected == ReportType.administrativeSummary,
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

          // 3. Bottom Action Bar (CSV, Preview, Print/Export)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Obx(() {
                final isGenerating = controller.isGenerating.value;
                return Row(
                  children: [
                    SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF166534),
                          backgroundColor: const Color(0xFFF0FDF4),
                          side: const BorderSide(color: Color(0xFF86EFAC)),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        icon: const Icon(Icons.table_view_rounded, size: 17),
                        label: const Text('CSV', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                        onPressed: isGenerating ? null : () => controller.exportCsv(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(color: AppColors.primaryDark, width: 1.4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('Preview', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          onPressed: isGenerating ? null : () => controller.previewPdf(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                          icon: isGenerating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.picture_as_pdf_rounded, size: 17),
                          label: Text(
                            isGenerating ? 'Wait...' : 'Export PDF',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                          onPressed: isGenerating ? null : () => controller.exportPdf(),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickFormTile({
    required String title,
    required String urdu,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      urdu,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _templateGridTile({
    required PdfReportsController controller,
    required ReportType type,
    required String title,
    required String tag,
    required IconData icon,
    required Color accent,
    required bool isSelected,
  }) {
    return Material(
      color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => controller.selectedReportType.value = type,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? AppColors.primaryDark : const Color(0xFFE2E8F0),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isSelected ? accent : accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 19,
                      color: isSelected ? Colors.white : accent,
                    ),
                  ),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? AppColors.primaryDark : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? AppColors.primaryDark : const Color(0xFFCBD5E1),
                        width: 1.5,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
                        : null,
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
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? accent : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetChip(String label, bool isSelected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryDark : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.primaryDark : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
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

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Select Month',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => setSheet(() => selectedYear--),
                      ),
                      Text(
                        '$selectedYear',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.primaryDark),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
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
                  return InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      controller.selectMonth(selectedYear, m);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isCurrentSel ? AppColors.primaryDark : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isCurrentSel ? AppColors.primaryDark : const Color(0xFFE2E8F0),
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
                              color: isCurrentSel ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${days}d',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isCurrentSel ? const Color(0xFFA7F3D0) : AppColors.textSecondary,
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
