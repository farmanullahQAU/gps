import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../theme/app_theme.dart';
import 'student_avatar.dart';

/// Dedicated, Reusable & Professional Student Selection Widget & Search Sheet
///
/// Designed for universal student selection across all screens (Individual Student Reports,
/// School Leaving Certificates, Student Records, etc.):
/// - Compact, institutional card showing Student Avatar, Roll # Badge, Full Name,
///   Father/Guardian Name (`S/O`), Admission #, Gender badge, and optional Previous/Next
///   stepper arrows (`1 / N`).
/// - Tapping opens [`showStudentPickerSheet`] — a fast, searchable bottom sheet with
///   instant filtering by Name, Father Name, Roll #, or Admission #, plus Boys/Girls/All
///   filter pills and active selection checkmarks.
class StudentSelectorCard extends StatelessWidget {
  final List<Student> students;
  final Student? selectedStudent;
  final ValueChanged<Student> onStudentSelected;
  final String? className;
  final VoidCallback? onClassTap;
  final bool showPrevNext;
  final String label;

  const StudentSelectorCard({
    super.key,
    required this.students,
    required this.selectedStudent,
    required this.onStudentSelected,
    this.className,
    this.onClassTap,
    this.showPrevNext = true,
    this.label = 'SELECTED STUDENT',
  });

  int get _activeIndex {
    final active = selectedStudent;
    if (active == null) return -1;
    return students.indexWhere((s) => s.id == active.id);
  }

  void _step(int delta) {
    final idx = _activeIndex;
    final next = idx + delta;
    if (idx < 0 || next < 0 || next >= students.length) return;
    onStudentSelected(students[next]);
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    if (students.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppTheme.iconTileBg(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.person_off_outlined, size: 20, color: muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No Enrolled Students in Class',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: headline),
                  ),
                  Text(
                    'Select a class with enrolled students to proceed',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            if (onClassTap != null)
              TextButton.icon(
                onPressed: onClassTap,
                icon: const Icon(Icons.class_outlined, size: 15),
                label: const Text('Change Class', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      );
    }

    final current = selectedStudent != null && students.any((s) => s.id == selectedStudent!.id)
        ? students.firstWhere((s) => s.id == selectedStudent!.id)
        : students.first;
    final idx = students.indexWhere((s) => s.id == current.id);
    final total = students.length;
    final isFemale = current.gender.trim().toLowerCase() == 'female' ||
        current.gender.trim().toLowerCase() == 'f';
    final isStruckOff = current.status != 'active';
    final roll = (current.rollNumber ?? '-').trim();

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: brand.withValues(alpha: 0.35), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: brand.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top compact bar: Label / Class Pill + Index & Prev/Next Stepper
          Container(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                if (className != null && className!.isNotEmpty) ...[
                  InkWell(
                    onTap: onClassTap,
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_rounded, size: 13, color: AppColors.primaryDark),
                          const SizedBox(width: 5),
                          Text(
                            className!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          if (onClassTap != null) ...[
                            const SizedBox(width: 2),
                            const Icon(Icons.arrow_drop_down_rounded, size: 15, color: AppColors.primaryDark),
                          ],
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  const Icon(Icons.person_pin_rounded, size: 14, color: AppColors.primaryDark),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
                const Spacer(),
                if (showPrevNext && total > 1) ...[
                  _stepperIconBtn(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Previous student',
                    onTap: idx > 0 ? () => _step(-1) : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '${idx + 1} / $total',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  _stepperIconBtn(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Next student',
                    onTap: idx >= 0 && idx < total - 1 ? () => _step(1) : null,
                  ),
                ] else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$total Students',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),

          // Main interactive student row (tapping opens searchable picker sheet)
          InkWell(
            onTap: () => showStudentPickerSheet(
              context: context,
              students: students,
              selectedStudent: current,
              className: className,
              onSelected: onStudentSelected,
            ),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(13)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  StudentAvatar(
                    name: current.fullName,
                    photoUrl: current.photoUrl,
                    gender: current.gender,
                    radius: 21,
                    badgeText: roll.isEmpty ? '-' : roll,
                    badgeColor: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                current.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: isFemale ? const Color(0xFFFCE7F3) : const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                isFemale ? 'Girl' : 'Boy',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: isFemale ? const Color(0xFFBE185D) : const Color(0xFF0369A1),
                                ),
                              ),
                            ),
                            if (isStruckOff) ...[
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  current.status.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Roll #$roll • S/O ${current.fatherOrGuardianName} • Adm #${current.admissionNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_search_rounded, size: 15, color: AppColors.primaryDark),
                        SizedBox(width: 4),
                        Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepperIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 26,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: enabled ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Icon(
          icon,
          size: 17,
          color: enabled ? AppColors.textPrimary : Colors.grey.shade400,
        ),
      ),
    );
  }
}

/// Opens the unified, searchable Student Picker Bottom Sheet.
Future<Student?> showStudentPickerSheet({
  required BuildContext context,
  required List<Student> students,
  Student? selectedStudent,
  String? className,
  ValueChanged<Student>? onSelected,
}) async {
  String query = '';
  String genderFilter = 'ALL'; // 'ALL' | 'BOYS' | 'GIRLS'

  return showModalBottomSheet<Student>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final totalBoys = students.where((s) {
            final g = s.gender.trim().toLowerCase();
            return g != 'female' && g != 'f';
          }).length;
          final totalGirls = students.length - totalBoys;

          final filtered = students.where((s) {
            final g = s.gender.trim().toLowerCase();
            final isGirl = g == 'female' || g == 'f';
            if (genderFilter == 'BOYS' && isGirl) return false;
            if (genderFilter == 'GIRLS' && !isGirl) return false;

            final q = query.trim().toLowerCase();
            if (q.isEmpty) return true;
            return s.fullName.toLowerCase().contains(q) ||
                s.fatherOrGuardianName.toLowerCase().contains(q) ||
                (s.rollNumber ?? '').toLowerCase().contains(q) ||
                s.admissionNumber.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            builder: (_, scrollController) {
              return Column(
                children: [
                  // Drag Handle
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Header Row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: const Icon(Icons.person_search_rounded, color: AppColors.primaryDark, size: 19),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                className != null && className.isNotEmpty
                                    ? 'Select Student — $className'
                                    : 'Select Student',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Search by roll number, student name, father name or admission #',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Text(
                            '${filtered.length} / ${students.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Search Field
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      autofocus: false,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'Type Roll #, Student Name, Father Name, or Adm #...',
                        hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppColors.primaryDark),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 17),
                                onPressed: () => setModalState(() => query = ''),
                              )
                            : null,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: const BorderSide(color: AppColors.primaryDark, width: 1.4),
                        ),
                      ),
                      onChanged: (val) => setModalState(() => query = val),
                    ),
                  ),

                  // Quick Gender Filter Pills (All | Boys | Girls)
                  if (totalBoys > 0 && totalGirls > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        children: [
                          _filterPill(
                            label: 'All (${students.length})',
                            selected: genderFilter == 'ALL',
                            color: AppColors.primaryDark,
                            onTap: () => setModalState(() => genderFilter = 'ALL'),
                          ),
                          const SizedBox(width: 6),
                          _filterPill(
                            label: 'Boys ($totalBoys)',
                            selected: genderFilter == 'BOYS',
                            color: const Color(0xFF0369A1),
                            onTap: () => setModalState(() => genderFilter = 'BOYS'),
                          ),
                          const SizedBox(width: 6),
                          _filterPill(
                            label: 'Girls ($totalGirls)',
                            selected: genderFilter == 'GIRLS',
                            color: const Color(0xFFBE185D),
                            onTap: () => setModalState(() => genderFilter = 'GIRLS'),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(height: 8),

                  const Divider(height: 1, color: Color(0xFFE2E8F0)),

                  // Student Roster List
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.search_off_rounded, size: 36, color: AppColors.textMuted),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'No matching student found',
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'No student matches "$query"',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final st = filtered[index];
                              final isSelected = st.id == selectedStudent?.id;
                              final roll = (st.rollNumber ?? '-').trim();
                              final isGirl = st.gender.trim().toLowerCase() == 'female' ||
                                  st.gender.trim().toLowerCase() == 'f';

                                return Material(
                                  color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                                  borderRadius: BorderRadius.circular(11),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.pop(ctx, st);
                                      onSelected?.call(st);
                                    },
                                    borderRadius: BorderRadius.circular(11),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: isSelected ? AppColors.primary : const Color(0xFFE2E8F0),
                                          width: isSelected ? 1.5 : 1.0,
                                        ),
                                      ),
                                      child: IntrinsicHeight(
                                        child: Row(
                                          children: [
                                            // Left status indicator strip
                                            Container(
                                              width: 4,
                                              decoration: BoxDecoration(
                                                color: isSelected ? AppColors.primary : const Color(0xFFE2E8F0),
                                                borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Student Avatar with Photo/Initial & Roll number badge exactly like Attendance page
                                            StudentAvatar(
                                              name: st.fullName,
                                              photoUrl: st.photoUrl,
                                              gender: st.gender,
                                              radius: 17,
                                              badgeText: roll.isEmpty ? '-' : roll,
                                              badgeColor: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 8),
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            st.fullName,
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 13.5,
                                                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                                                              color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                          decoration: BoxDecoration(
                                                            color: isGirl ? const Color(0xFFFCE7F3) : const Color(0xFFE0F2FE),
                                                            borderRadius: BorderRadius.circular(4),
                                                          ),
                                                          child: Text(
                                                            isGirl ? 'F' : 'M',
                                                            style: TextStyle(
                                                              fontSize: 9,
                                                              fontWeight: FontWeight.w800,
                                                              color: isGirl ? const Color(0xFFBE185D) : const Color(0xFF0369A1),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 1.5),
                                                    Row(
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            'S/O ${st.fatherOrGuardianName}',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: const TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w500,
                                                              color: AppColors.textSecondary,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Text(
                                                          '• Adm #${st.admissionNumber}',
                                                          style: const TextStyle(
                                                            fontSize: 10.5,
                                                            color: AppColors.textMuted,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (isSelected)
                                              const Padding(
                                                padding: EdgeInsets.only(right: 10),
                                                child: Icon(Icons.check_circle_rounded, color: AppColors.primaryDark, size: 20),
                                              )
                                            else
                                              const Padding(
                                                padding: EdgeInsets.only(right: 10),
                                                child: Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 18),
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
                ],
              );
            },
          );
        },
      );
    },
  );
}

Widget _filterPill({
  required String label,
  required bool selected,
  required Color color,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? color : const Color(0xFFE2E8F0),
          width: selected ? 1.3 : 1.0,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? color : AppColors.textSecondary,
        ),
      ),
    ),
  );
}
