import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../modules/admin/admin_controller.dart';
import '../../modules/attendance/attendance_controller.dart';
import '../../modules/auth/auth_controller.dart';
import '../database/app_database.dart';
import '../theme/app_theme.dart';

/// Shared bottom sheet for choosing the active class (Kachi – Class 5).
Future<void> showClassPickerSheet(BuildContext context, AttendanceController controller) async {
  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Obx(() {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Select Class',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${controller.classesList.length} Classes',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                            margin: const EdgeInsets.only(bottom: 7),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFF8FAFC) : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.border,
                                width: isSelected ? 1.6 : 1.0,
                              ),
                            ),
                            child: InkWell(
                              onTap: () async {
                                Navigator.pop(ctx);
                                await controller.switchClassById(c.id);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    // Class Badge
                                    Container(
                                      width: 36,
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primary : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Text(
                                        c.numericLevel == 0 ? 'K' : '${c.numericLevel}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w900,
                                          color: isSelected ? Colors.white : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Title and Form Master
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            c.name,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isMyClass ? 'Form Master: You' : 'Form Master: $fmName',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: isMyClass ? const Color(0xFF166534) : AppColors.textSecondary,
                                              fontWeight: isMyClass ? FontWeight.w600 : FontWeight.normal,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Notification badge for student count
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                      decoration: BoxDecoration(
                                        color: count > 0 ? const Color(0xFFEFF6FF) : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: count > 0 ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.people_outline_rounded,
                                            size: 13,
                                            color: count > 0 ? const Color(0xFF1E40AF) : AppColors.textMuted,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$count',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: count > 0 ? const Color(0xFF1E40AF) : AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected) ...[
                                      const SizedBox(width: 6),
                                      const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
                                    ],
                                  ],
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
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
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
                            color: const Color(0xFFCBD5E1),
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
                              color: AppColors.primaryDark,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              cls.numericLevel == 0 ? 'K' : '${cls.numericLevel}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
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
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '$enrolledCount Enrolled Students • Select in-charge teacher',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${teachers.length} Staff',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (teachers.length > 4) ...[
                        const SizedBox(height: 10),
                        TextField(
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            hintText: 'Search teacher by name or designation...',
                            hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppColors.primaryDark),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.border),
                            ),
                          ),
                          onChanged: (v) => setModalState(() => searchQuery = v),
                        ),
                      ],

                      const SizedBox(height: 10),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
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
                              color: isAssigned ? const Color(0xFFF0FDF4) : Colors.white,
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
                                      color: isAssigned ? AppColors.primary : const Color(0xFFE2E8F0),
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
                                              ? AppColors.primaryDark
                                              : (isHT ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9)),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Text(
                                          initials,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: isAssigned
                                                ? Colors.white
                                                : (isHT ? const Color(0xFFB45309) : AppColors.primaryDark),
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
                                                      color: isAssigned ? AppColors.primaryDark : AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    color: isHT ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    isHT ? 'HT' : (t.designation ?? 'PST'),
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w800,
                                                      color: isHT ? const Color(0xFFB45309) : const Color(0xFF1D4ED8),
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
                                                color: isAssigned ? const Color(0xFF166534) : AppColors.textSecondary,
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
                                            color: AppColors.primaryDark,
                                            borderRadius: BorderRadius.circular(7),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.check_rounded, size: 13, color: Colors.white),
                                              SizedBox(width: 3),
                                              Text(
                                                'Assigned',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(7),
                                            border: Border.all(color: const Color(0xFFCBD5E1)),
                                          ),
                                          child: const Text(
                                            'Assign',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primaryDark,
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

