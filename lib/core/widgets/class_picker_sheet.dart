import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../modules/admin/admin_controller.dart';
import '../../modules/attendance/attendance_controller.dart';
import '../../modules/auth/auth_controller.dart';
import '../database/app_database.dart';
import '../theme/app_theme.dart';

/// Reusable Samsung One UI pill chip for switching the active class across the app.
class OneUiClassChip extends StatelessWidget {
  final AttendanceController attendanceCtrl;
  final Future<void> Function()? onClassChanged;
  final bool showSection;

  const OneUiClassChip({
    super.key,
    required this.attendanceCtrl,
    this.onClassChanged,
    this.showSection = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.brandSoftBg(context);
    final fg = AppTheme.onBrandSoftBg(context);

    return Obx(() {
      final cls = attendanceCtrl.selectedClass.value?.name ?? 'Select Class';
      final sec = attendanceCtrl.selectedSection.value?.name;
      final label = (showSection && sec != null && sec.isNotEmpty) ? '$cls · $sec' : cls;

      return Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () async {
            await showClassPickerSheet(context, attendanceCtrl);
            if (onClassChanged != null) {
              await onClassChanged!();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.class_rounded, size: 15, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: fg),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Shared Samsung One UI bottom sheet for choosing the active class (Kachi – Class 5).
Future<void> showClassPickerSheet(BuildContext context, AttendanceController controller) async {
  await showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.canvas(context),
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final surfaceColor = AppTheme.surface(ctx);
      final headlineColor = AppTheme.headline(ctx);
      final mutedColor = AppTheme.muted(ctx);
      final brandColor = AppTheme.brand(ctx);
      final brandSoftBg = AppTheme.brandSoftBg(ctx);
      final iconBg = AppTheme.iconTileBg(ctx);
      final primaryCtaFg = AppTheme.primaryCtaFg(ctx);

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Obx(() {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Select Class',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.35,
                            color: headlineColor,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${controller.classesList.length} Classes',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: mutedColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: controller.classesList.map((c) {
                          final isSelected = controller.selectedClass.value?.id == c.id;
                          final count = controller.classEnrollmentMap[c.id] ?? 0;
                          final fmName = controller.classFormMasterNameMap[c.id] ?? 'Unassigned';
                          final auth = Get.find<AuthController>();
                          final user = auth.currentUser.value;
                          final isAdmin = user?.isAdmin ?? false;
                          final isMyClass = !isAdmin && (controller.classFormMasterIdMap[c.id] == user?.id);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(20),
                              border: isSelected ? Border.all(color: brandColor, width: 1.8) : null,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () async {
                                  Navigator.pop(ctx);
                                  await controller.switchClassById(c.id);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(
                                    children: [
                                      // Circular One UI Grade Badge
                                      Container(
                                        width: 42,
                                        height: 42,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSelected ? brandColor : brandSoftBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          c.numericLevel == 0 ? 'K' : '${c.numericLevel}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: isSelected ? primaryCtaFg : brandColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 13),
                                      // Title and Form Master
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              c.name,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.2,
                                                color: isSelected ? brandColor : headlineColor,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              isMyClass ? 'Form Master: You' : 'Form Master: $fmName',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isMyClass ? brandColor : mutedColor,
                                                fontWeight: isMyClass ? FontWeight.w600 : FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Clean borderless student count pill
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: count > 0 ? brandSoftBg : iconBg,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.people_outline_rounded,
                                              size: 13.5,
                                            color: count > 0 ? brandColor : mutedColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$count',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: count > 0 ? brandColor : mutedColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected) ...[
                                      const SizedBox(width: 6),
                                      Icon(Icons.check_circle_rounded, color: brandColor, size: 18),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      );
    },
  );
}








/// Compact, professional bottom sheet for Head Teacher (Admin) to assign or change a class's Form Master.
Future<void> showAssignFormMasterSheet(BuildContext context, ClassesData cls) async {
  final authCtrl = Get.find<AuthController>();
  final isAdmin = authCtrl.currentUser.value?.isAdmin ?? false;
  if (!isAdmin) {
    Get.snackbar(
      'Head Teacher Permission Required',
      'Only the Head Teacher can assign or change class Form Masters.',
    );
    return;
  }

  final adminCtrl = Get.find<AdminController>();
  final attCtrl = Get.find<AttendanceController>();
  if (adminCtrl.teachers.isEmpty) {
    await adminCtrl.loadAllAdminData();
  }
  if (!context.mounted) return;

  final currentTeacherId = attCtrl.classFormMasterIdMap[cls.id];
  final enrolledCount = attCtrl.classEnrollmentMap[cls.id] ?? 0;
  String searchQuery = '';

  await showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final surfaceColor = AppTheme.surface(ctx);
      final bentoBorder = AppTheme.bentoBorder(ctx);
      final headlineColor = AppTheme.headline(ctx);
      final mutedColor = AppTheme.muted(ctx);
      final brandColor = AppTheme.brand(ctx);
      final brandSoftBg = AppTheme.brandSoftBg(ctx);
      final iconBg = AppTheme.iconTileBg(ctx);
      final primaryCtaFg = AppTheme.primaryCtaFg(ctx);

      return StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(ctx).viewInsets.bottom + 14,
                ),
                child: Obx(() {
                  final teachers = adminCtrl.teachers;
                  final q = searchQuery.trim().toLowerCase();
                  final filtered = teachers.where((t) {
                    if (q.isEmpty) return true;
                    return t.name.toLowerCase().contains(q) ||
                        (t.designation ?? '').toLowerCase().contains(q) ||
                        t.role.toLowerCase().contains(q);
                  }).toList();

                  // Build reverse lookup: teacherId -> list of assigned class names
                  final Map<String, List<String>> assignedClassesByTeacher = {};
                  for (final c in attCtrl.classesList) {
                    final tId = attCtrl.classFormMasterIdMap[c.id];
                    if (tId != null && tId.isNotEmpty) {
                      assignedClassesByTeacher.putIfAbsent(tId, () => []).add(c.name);
                    }
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: bentoBorder,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Header Row with Class Badge & Summary
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: brandColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              cls.numericLevel == 0 ? 'K' : '${cls.numericLevel}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: primaryCtaFg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Assign Form Master • ${cls.name}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: headlineColor,
                                  ),
                                ),
                                Text(
                                  '$enrolledCount Enrolled Students • Select in-charge teacher',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: bentoBorder),
                            ),
                            child: Text(
                              '${teachers.length} Staff',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: mutedColor,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (teachers.length > 4) ...[
                        const SizedBox(height: 10),
                        TextField(
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: headlineColor),
                          decoration: InputDecoration(
                            hintText: 'Search teacher by name or designation...',
                            hintStyle: TextStyle(fontSize: 12, color: mutedColor),
                            prefixIcon: Icon(Icons.search_rounded, size: 18, color: brandColor),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            filled: true,
                            fillColor: iconBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: bentoBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: bentoBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: brandColor, width: 1.5),
                            ),
                          ),
                          onChanged: (v) => setModalState(() => searchQuery = v),
                        ),
                      ],

                      const SizedBox(height: 10),
                      Divider(height: 1, color: bentoBorder),
                      const SizedBox(height: 8),

                      // Compact Faculty List
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final t = filtered[idx];
                            final isAssigned = t.id == currentTeacherId;
                            final isHT = t.role == 'admin' || t.role == 'head_teacher';
                            final initials = t.name.trim().isNotEmpty
                                ? t.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join()
                                : 'T';
                            final assignedClasses = assignedClassesByTeacher[t.id] ?? const [];

                            return Material(
                              color: isAssigned ? brandSoftBg : surfaceColor,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () async {
                                  Navigator.pop(ctx);
                                  await adminCtrl.assignClassFormMaster(
                                    classId: cls.id,
                                    className: cls.name,
                                    teacherId: t.id,
                                    teacherName: t.name,
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: isAssigned ? brandColor : bentoBorder,
                                      width: isAssigned ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      // Initials Avatar
                                      Container(
                                        width: 34,
                                        height: 34,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isAssigned
                                              ? brandColor
                                              : (isHT ? const Color(0xFFFEF3C7) : iconBg),
                                          borderRadius: BorderRadius.circular(9),
                                          border: isAssigned ? null : Border.all(color: bentoBorder),
                                        ),
                                        child: Text(
                                          initials,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: isAssigned
                                                ? primaryCtaFg
                                                : (isHT ? const Color(0xFFB45309) : brandColor),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    t.name,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w800,
                                                      color: isAssigned ? brandColor : headlineColor,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    color: isHT ? const Color(0xFFFEF3C7) : brandSoftBg,
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    isHT ? 'HT' : (t.designation ?? 'PST'),
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w800,
                                                      color: isHT ? const Color(0xFFB45309) : brandColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              assignedClasses.isEmpty
                                                  ? 'Currently unassigned to any class'
                                                  : 'In-charge: ${assignedClasses.join(", ")}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: assignedClasses.isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                                                color: isAssigned ? brandColor : mutedColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isAssigned)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: brandColor,
                                            borderRadius: BorderRadius.circular(7),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.check_rounded, size: 13, color: primaryCtaFg),
                                              const SizedBox(width: 3),
                                              Text(
                                                'Assigned',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: primaryCtaFg,
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: iconBg,
                                            borderRadius: BorderRadius.circular(7),
                                            border: Border.all(color: bentoBorder),
                                          ),
                                          child: Text(
                                            'Assign',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: brandColor,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          );
        },
      );
    },
  );
}

