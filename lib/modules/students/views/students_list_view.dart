import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/student_avatar.dart';
import '../students_controller.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import 'student_id_card_view.dart';
import 'student_status_governance_view.dart';
import 'enroll_student_view.dart';
import 'whatsapp_parent_alert_view.dart';

class StudentsListView extends StatelessWidget {
  final bool showAppBar;
  const StudentsListView({super.key, this.showAppBar = true});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StudentsController>();
    final attendanceCtrl = Get.find<AttendanceController>();

    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: showAppBar
          ? AppBar(
              title: Text(
                'Students & QR ID Cards',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: headline),
              ),
              backgroundColor: surface,
              foregroundColor: headline,
              elevation: 0,
              actions: [
                Obx(() {
                  if (!controller.isCurrentUserAdmin) {
                    return const SizedBox.shrink();
                  }
                  final selecting = controller.isSelectionMode.value;
                  return IconButton(
                    tooltip: selecting ? 'Cancel Selection' : 'Select Students to Delete',
                    icon: Icon(
                      selecting ? Icons.close_rounded : Icons.delete_sweep_outlined,
                      size: 22,
                    ),
                    onPressed: () => controller.toggleSelectionMode(),
                  );
                }),
              ],
            )
          : null,
      body: AdaptiveContentContainer(
        maxWidth: 960,
        child: Column(
          children: [
          // 1. Class Switcher Header, Search & Status Filter Bar
          Container(
            color: surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    // Precise, professional Class Selection Dropdown
                    Obx(() {
                      final cls = attendanceCtrl.selectedClass.value?.name ?? 'Class';
                      final sec = attendanceCtrl.selectedSection.value?.name;
                      final label = sec == null ? cls : '$cls · $sec';

                      return InkWell(
                        onTap: () async {
                          await showClassPickerSheet(context, attendanceCtrl);
                          await controller.loadStudents();
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: border, width: 1.2),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: headline,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.arrow_drop_down_rounded, size: 20, color: muted),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: TextField(
                          onChanged: (val) {
                            controller.searchQuery.value = val;
                            controller.loadStudents();
                          },
                          style: TextStyle(fontSize: 13, color: headline),
                          decoration: InputDecoration(
                            hintText: 'Search roll, name, admission...',
                            hintStyle: TextStyle(fontSize: 12, color: muted),
                            prefixIcon: Icon(Icons.search_rounded, size: 18, color: muted),
                            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                            filled: true,
                            fillColor: canvas,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: border),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Obx(() {
                  final hasCustomFilter = controller.statusFilter.value != 'active' ||
                      controller.genderFilter.value != 'all' ||
                      controller.searchQuery.value.trim().isNotEmpty;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Row 1: Full-width Samsung One UI Status Segmented Pills (no hidden scroll)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: canvas,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _statusChip(context, controller, 'active', 'Active')),
                            Expanded(child: _statusChip(context, controller, 'inactive', 'Struck Off')),
                            Expanded(child: _statusChip(context, controller, 'slc_issued', 'SLC')),
                            Expanded(child: _statusChip(context, controller, 'all', 'All')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Row 2: Clearly Labeled Gender Pills + 1-Tap Reset
                      Row(
                        children: [
                          Text(
                            'Gender',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: muted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _genderChip(context, controller, 'all', 'All', Icons.people_outline_rounded),
                                  const SizedBox(width: 6),
                                  _genderChip(context, controller, 'male', 'Boys', Icons.male_rounded),
                                  const SizedBox(width: 6),
                                  _genderChip(context, controller, 'female', 'Girls', Icons.female_rounded),
                                ],
                              ),
                            ),
                          ),
                          if (hasCustomFilter) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () {
                                controller.statusFilter.value = 'active';
                                controller.genderFilter.value = 'all';
                                controller.searchQuery.value = '';
                                controller.loadStudents();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.brandSoftBg(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Reset',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.onBrandSoftBg(context),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
          Divider(height: 1, color: border),

          // Admin-only Multi-Select Delete Action Bar
          Obx(() {
            if (!controller.isCurrentUserAdmin || !controller.isSelectionMode.value) {
              return const SizedBox.shrink();
            }
            final count = controller.selectedStudentIds.length;
            final allSelected = controller.students.isNotEmpty && count == controller.students.length;
            return Container(
              color: const Color(0xFFFEF2F2),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.checklist_rounded, size: 18, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$count selected',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF991B1B),
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: const Color(0xFF991B1B),
                    ),
                    onPressed: () => allSelected
                        ? controller.clearSelection()
                        : controller.selectAllVisible(),
                    child: Text(
                      allSelected ? 'Clear' : 'Select All',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    onPressed: count == 0
                        ? null
                        : () => _showDeleteConfirmationDialog(context, controller),
                    icon: const Icon(Icons.delete_forever_rounded, size: 16),
                    label: Text(
                      'Delete ($count)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          }),

          // 2. Student List
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const Center(child: CircularProgressIndicator());
              }

              if (controller.students.isEmpty) {
                final hasFilter = controller.searchQuery.value.trim().isNotEmpty ||
                    controller.statusFilter.value != 'active' ||
                    controller.genderFilter.value != 'all';
                final clsLabel = attendanceCtrl.selectedClass.value?.name ?? 'Current Class';
                final statusLabel = switch (controller.statusFilter.value) {
                  'slc_issued' => 'SLC Issued',
                  'inactive' => 'Struck Off',
                  'all' => 'All Records',
                  _ => clsLabel,
                };
                return AppEmptyState(
                  icon: hasFilter ? Icons.filter_alt_off_outlined : Icons.people_outline_rounded,
                  badgeText: statusLabel,
                  title: hasFilter ? 'No Matching Students' : 'No Students in $clsLabel',
                  message: hasFilter
                      ? 'No students match your current search or status filter in $clsLabel.'
                      : 'Enroll your first student or import a class roster to start managing attendance and ID cards.',
                  primaryActionLabel: hasFilter ? 'Reset Filters' : 'Enroll Student',
                  primaryActionIcon: hasFilter ? Icons.restart_alt_rounded : Icons.person_add_alt_1_rounded,
                  onPrimaryAction: hasFilter
                      ? () {
                          controller.searchQuery.value = '';
                          controller.statusFilter.value = 'active';
                          controller.genderFilter.value = 'all';
                          controller.loadStudents();
                        }
                      : () => Get.to(() => const EnrollStudentView()),
                  secondaryActionLabel: 'Switch Class',
                  secondaryActionIcon: Icons.swap_horiz_rounded,
                  onSecondaryAction: () async {
                    await showClassPickerSheet(context, attendanceCtrl);
                    await controller.loadStudents();
                  },
                );
              }

              final isSelecting = controller.isSelectionMode.value;
              final isAdmin = controller.isCurrentUserAdmin;
              // Subscribe outer Obx to selectedStudentIds mutations (Select All / Clear / Toggle)
              final _ = controller.selectedStudentIds.length;

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                itemCount: controller.students.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (ctx, index) {
                  final s = controller.students[index];
                  final isActive = s.status == 'active';
                  final isSelected = controller.selectedStudentIds.contains(s.id);

                  return Material(
                    color: isSelected ? context.colorScheme.errorContainer : surface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        if (isSelecting) {
                          controller.toggleStudentSelection(s.id);
                        } else {
                          _showStudentQuickViewSheet(context, controller, attendanceCtrl, s);
                        }
                      },
                      onLongPress: isAdmin
                          ? () => controller.toggleSelectionMode(initialStudentId: s.id)
                          : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: AppTheme.surface(context),
                          borderRadius: BorderRadius.circular(18),
                          border: isSelected
                              ? Border.all(color: context.colorScheme.error, width: 1.5)
                              : null,
                        ),
                        child: Row(
                          children: [
                            if (isSelecting) ...[
                              Checkbox(
                                value: isSelected,
                                activeColor: context.colorScheme.error,
                                visualDensity: VisualDensity.compact,
                                onChanged: (_) => controller.toggleStudentSelection(s.id),
                              ),
                              const SizedBox(width: 4),
                            ],
                            // Avatar
                            StudentAvatar(
                              name: s.fullName,
                              photoUrl: s.photoUrl,
                              gender: s.gender,
                              radius: 22,
                              badgeText: s.rollNumber ?? '${index + 1}',
                              badgeColor: isActive ? context.colorScheme.primary : Colors.grey.shade600,
                            ),
                            const SizedBox(width: 12),

                            // Middle Info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: headline),
                                        ),
                                      ),
                                      if (!isActive)
                                        Container(
                                          margin: const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: s.status == 'inactive'
                                                ? const Color(0xFFFEE2E2)
                                                : (s.status == 'graduated'
                                                    ? const Color(0xFFE0E7FF)
                                                    : context.semanticColors.warningContainer),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            s.status == 'inactive'
                                                ? 'STRUCK OFF'
                                                : (s.status == 'transferred'
                                                    ? 'SLC ISSUED'
                                                    : (s.status == 'graduated'
                                                        ? 'SLC • GRADUATED'
                                                        : s.status.toUpperCase())),
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: s.status == 'inactive'
                                                  ? const Color(0xFF991B1B)
                                                  : (s.status == 'graduated'
                                                      ? const Color(0xFF3730A3)
                                                      : const Color(0xFF92400E)),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'S/O: ${s.fatherOrGuardianName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11.5, color: muted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Action Buttons (Edit Profile + QR ID Card)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isAdmin) ...[
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined, size: 19, color: muted),
                                    tooltip: 'Edit Student Profile',
                                    padding: const EdgeInsets.all(6),
                                    constraints: const BoxConstraints(),
                                    onPressed: () => Get.to(() => EnrollStudentView(studentToEdit: s)),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                InkWell(
                                  onTap: () {
                                    final className = attendanceCtrl.selectedClass.value?.name ?? 'Class 1';
                                    final sectionName = attendanceCtrl.selectedSection.value?.name ?? 'Section A';

                                    Get.to(() => StudentIdCardView(
                                          student: s,
                                          schoolName: 'Govt Primary School Gulbahar No. 1 Peshawar',
                                          className: className,
                                          sectionName: sectionName,
                                        ));
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppTheme.brandSoftBg(context),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.qr_code_2_rounded, size: 15, color: AppTheme.onBrandSoftBg(context)),
                                        const SizedBox(width: 4),
                                        Text(
                                          'ID',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.onBrandSoftBg(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            }),
          ),

          // 3. One UI Bottom Action Bar (CSV Import + Enroll Student)
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(context).padding.bottom + 12,
            ),
            color: canvas,
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: surface,
                        foregroundColor: headline,
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text(
                        'CSV Import',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      onPressed: () => _showBulkCsvImportSheet(context, controller),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryCtaBg(context),
                        foregroundColor: AppTheme.primaryCtaFg(context),
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                      label: const Text(
                        'Enroll New Student',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      onPressed: () => Get.to(() => const EnrollStudentView()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _statusChip(BuildContext context, StudentsController controller, String statusKey, String label) {
    final isSelected = controller.statusFilter.value == statusKey;
    final brand = AppTheme.brand(context);
    final muted = AppTheme.muted(context);
    return GestureDetector(
      onTap: () {
        controller.statusFilter.value = statusKey;
        controller.loadStudents();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? brand : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : muted,
          ),
        ),
      ),
    );
  }

  Widget _genderChip(
    BuildContext context,
    StudentsController controller,
    String genderKey,
    String label,
    IconData icon,
  ) {
    final isSelected = controller.genderFilter.value == genderKey;
    final brand = AppTheme.brand(context);
    final muted = AppTheme.muted(context);
    final canvas = AppTheme.canvas(context);
    return GestureDetector(
      onTap: () {
        controller.genderFilter.value = genderKey;
        controller.loadStudents();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? brand : canvas,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: isSelected ? Colors.white : muted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? Colors.white : muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Professional Student Details Quick-View Bottom Sheet
  void _showStudentQuickViewSheet(
    BuildContext context,
    StudentsController controller,
    AttendanceController attendanceCtrl,
    Student student,
  ) {
    final className = attendanceCtrl.selectedClass.value?.name ?? 'Class';
    final sectionName = attendanceCtrl.selectedSection.value?.name ?? 'Section A';
    final isActive = student.status == 'active';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle pill
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header with Avatar and Basic Info
                  Row(
                    children: [
                      StudentAvatar(
                        name: student.fullName,
                        photoUrl: student.photoUrl,
                        gender: student.gender,
                        radius: 34,
                        badgeText: student.rollNumber,
                        badgeColor: isActive ? AppColors.primaryDark : Colors.grey.shade600,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.fullName,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'S/O: ${student.fatherOrGuardianName}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '$className • $sectionName',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isActive ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    student.status.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: isActive ? const Color(0xFF166534) : const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Information Cards
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        _infoRow('Admission Number', student.admissionNumber, icon: Icons.badge_outlined),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow('Roll Number', student.rollNumber ?? 'Not Assigned', icon: Icons.format_list_numbered_rounded),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow('Date of Admission', student.admissionDate, icon: Icons.calendar_today_rounded),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow('Date of Birth', student.dateOfBirth ?? 'Not Recorded', icon: Icons.cake_outlined),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow('Student B-Form / CNIC', student.studentCnic ?? 'Not Provided', icon: Icons.credit_card_rounded),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow('Father CNIC', student.fatherCnic ?? 'Not Provided', icon: Icons.person_outline_rounded),
                        const Divider(height: 18, color: Color(0xFFE2E8F0)),
                        _infoRow(
                          'Vaccination',
                          student.isVaccinated ? 'Immunized ✓' : 'Not Recorded',
                          icon: Icons.health_and_safety_outlined,
                          valueColor: student.isVaccinated ? const Color(0xFF16A34A) : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Action Row: Quick Navigation (Edit Profile & QR ID Card)
                  Row(
                    children: [
                      if (Get.isRegistered<AuthController>() &&
                          (Get.find<AuthController>().currentUser.value?.isAdmin ?? false)) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryDark,
                              side: const BorderSide(color: AppColors.primaryDark),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text(
                              'Edit Profile',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              Get.to(() => EnrollStudentView(studentToEdit: student));
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(color: AppColors.primaryDark),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: const Text(
                            'QR ID Card',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            Get.to(() => StudentIdCardView(
                                  student: student,
                                  schoolName: 'Govt Primary School Gulbahar No. 1 Peshawar',
                                  className: className,
                                  sectionName: sectionName,
                                ));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Action: Dedicated Student Status, Strike-Off & Re-Admission Governance (Admin / Head Teacher Only)
                  if (Get.isRegistered<AuthController>() &&
                      (Get.find<AuthController>().currentUser.value?.isAdmin ?? false)) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isActive ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                          side: BorderSide(
                            color: isActive ? const Color(0xFFF87171) : const Color(0xFF4ADE80),
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: Icon(
                          isActive ? Icons.person_remove_outlined : Icons.how_to_reg_rounded,
                          size: 18,
                        ),
                        label: Text(
                          isActive
                              ? 'Strike Off / Manage Status'
                              : (student.status == 'inactive' ? 'Re-Admit / Status Record' : 'View SLC / Status Record'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Get.to(() => StudentStatusGovernanceView(student: student));
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Action: WhatsApp Parent (Clean, focused single action)
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 19),
                      label: const Text(
                        'Send WhatsApp to Parent',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Get.to(() => WhatsAppParentAlertView(
                              student: student,
                              className: className,
                              initialType: 'absent',
                            ));
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _infoRow(String label, String value, {required IconData icon, Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  void _showBulkCsvImportSheet(BuildContext context, StudentsController controller) {
    final csvCtrl = TextEditingController();
    String? pickedFileName;
    int pickedRowCount = 0;
    int importMode = 0; // 0: Upload File, 1: Paste CSV
    bool showFormatGuide = false;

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
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              0,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Import Students (CSV)',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Clean 2-Tab Mode Switcher
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => importMode = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: importMode == 0 ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: importMode == 0
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.05),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.upload_file_rounded,
                                    size: 15,
                                    color: importMode == 0 ? AppColors.primaryDark : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Upload File',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: importMode == 0 ? FontWeight.w800 : FontWeight.w600,
                                      color: importMode == 0 ? AppColors.primaryDark : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => importMode = 1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: importMode == 1 ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: importMode == 1
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.05),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.content_paste_rounded,
                                    size: 15,
                                    color: importMode == 1 ? AppColors.primaryDark : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Paste CSV',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: importMode == 1 ? FontWeight.w800 : FontWeight.w600,
                                      color: importMode == 1 ? AppColors.primaryDark : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  if (importMode == 0) ...[
                    // Upload File Tab
                    InkWell(
                      onTap: () async {
                        try {
                          final file = await FilePicker.pickFile(
                            type: FileType.custom,
                            allowedExtensions: ['csv', 'txt'],
                          );

                          if (file != null && file.path != null) {
                            final ioFile = File(file.path!);
                            final content = await ioFile.readAsString();
                            final lineCount = content
                                .split(RegExp(r'\r?\n'))
                                .where((l) => l.trim().isNotEmpty)
                                .length;

                            setModalState(() {
                              pickedFileName = file.name;
                              pickedRowCount = lineCount;
                              csvCtrl.text = content;
                            });
                          }
                        } catch (e) {
                          Get.snackbar(
                            'File Error',
                            'Could not read file: $e',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                        decoration: BoxDecoration(
                          color: pickedFileName != null ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: pickedFileName != null ? const Color(0xFF86EFAC) : const Color(0xFFCBD5E1),
                            width: 1.3,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: pickedFileName != null ? const Color(0xFFDCFCE7) : AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                pickedFileName != null ? Icons.check_circle_rounded : Icons.file_open_rounded,
                                color: pickedFileName != null ? const Color(0xFF16A34A) : AppColors.primaryDark,
                                size: 22,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              pickedFileName ?? 'Choose .CSV or .TXT File',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: pickedFileName != null ? const Color(0xFF166534) : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              pickedFileName != null
                                  ? '$pickedRowCount rows ready • Tap to change file'
                                  : 'Select an exported Excel or EMIS roster file',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: pickedFileName != null ? const Color(0xFF15803D) : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    // Paste CSV Tab
                    TextField(
                      controller: csvCtrl,
                      maxLines: 5,
                      onChanged: (_) => setModalState(() {}),
                      style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        hintText: 'AdmissionNo, RollNo, Name, FatherName, Gender, Phone...',
                        hintStyle: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // Collapsible Format Guide (Clean & Optional)
                  InkWell(
                    onTap: () => setModalState(() => showFormatGuide = !showFormatGuide),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Supported column formats (auto-detected)',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                            ),
                          ),
                          Icon(
                            showFormatGuide ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showFormatGuide)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        '• Current Class: AdmissionNo, RollNo, FullName, FatherName, Gender, Phone, BForm\n'
                        '• Multi-Class: ClassName, SectionName, AdmissionNo, RollNo, FullName, FatherName, Gender, Phone\n'
                        '• EMIS CSV: ADM_NO, STD_NAME, STD_FNAME, CLASS, SECTION, GENDER, CNIC',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontFamily: 'monospace',
                          color: Color(0xFF334155),
                          height: 1.45,
                        ),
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
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                      label: Text(
                        pickedRowCount > 0 && importMode == 0
                            ? 'Import $pickedRowCount Rows'
                            : 'Import Students',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      onPressed: () async {
                        final raw = csvCtrl.text.trim();
                        if (raw.isEmpty) {
                          Get.snackbar('Input Required', 'Please choose a CSV file or paste rows first.');
                          return;
                        }
                        Navigator.pop(ctx);
                        await controller.importStudentsFromCsv(raw);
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

  void _showDeleteConfirmationDialog(
    BuildContext context,
    StudentsController controller, {
    List<Student>? explicitStudents,
  }) {
    if (!controller.isCurrentUserAdmin) return;
    final targetCount = explicitStudents?.length ?? controller.selectedStudentIds.length;
    if (targetCount == 0) return;

    final textCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          final isConfirmed = textCtrl.text.trim() == 'DELETE';
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Delete $targetCount Student${targetCount == 1 ? '' : 's'}?',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This action will permanently remove $targetCount selected student${targetCount == 1 ? '' : 's'} from this school and sync the deletion to the server.',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Type DELETE below to confirm:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: textCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'DELETE',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                ),
                onPressed: isConfirmed
                    ? () async {
                        Navigator.pop(ctx);
                        await controller.deleteSelectedStudents(
                          confirmationText: textCtrl.text,
                          explicitStudents: explicitStudents,
                        );
                      }
                    : null,
                child: const Text('Delete Permanently', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }
}
