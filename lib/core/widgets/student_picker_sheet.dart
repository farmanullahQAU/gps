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
    backgroundColor: AppTheme.canvas(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = AppTheme.isDark(modalCtx);
          final surface = AppTheme.surface(modalCtx);
          final headline = AppTheme.headline(modalCtx);
          final muted = AppTheme.muted(modalCtx);
          final brand = AppTheme.brand(modalCtx);
          final brandSoftBg = AppTheme.brandSoftBg(modalCtx);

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
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            minChildSize: 0.48,
            builder: (_, scrollController) {
              return Column(
                children: [
                  // Drag Handle
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),

                  // Header Row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: brandSoftBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.person_search_rounded, color: brand, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Student',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: headline,
                                  letterSpacing: -0.25,
                                ),
                              ),
                              if (className != null && className.isNotEmpty)
                                Text(
                                  className,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: brandSoftBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${filtered.length} / ${students.length}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.onBrandSoftBg(modalCtx),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Samsung One UI Search Pill
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      autofocus: false,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: headline),
                      decoration: InputDecoration(
                        hintText: 'Search name, father, roll #, adm #...',
                        hintStyle: TextStyle(fontSize: 13, color: muted),
                        prefixIcon: Icon(Icons.search_rounded, size: 20, color: muted),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded, size: 18, color: muted),
                                onPressed: () => setModalState(() => query = ''),
                              )
                            : null,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        filled: true,
                        fillColor: surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: brand, width: 1.4),
                        ),
                      ),
                      onChanged: (val) => setModalState(() => query = val),
                    ),
                  ),

                  // Gender Filter Pills
                  if (totalBoys > 0 && totalGirls > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Row(
                        children: [
                          _filterPill(
                            context: modalCtx,
                            label: 'All (${students.length})',
                            selected: genderFilter == 'ALL',
                            color: brand,
                            onTap: () => setModalState(() => genderFilter = 'ALL'),
                          ),
                          const SizedBox(width: 8),
                          _filterPill(
                            context: modalCtx,
                            label: 'Boys ($totalBoys)',
                            selected: genderFilter == 'BOYS',
                            color: const Color(0xFF0284C7),
                            onTap: () => setModalState(() => genderFilter = 'BOYS'),
                          ),
                          const SizedBox(width: 8),
                          _filterPill(
                            context: modalCtx,
                            label: 'Girls ($totalGirls)',
                            selected: genderFilter == 'GIRLS',
                            color: const Color(0xFFDB2777),
                            onTap: () => setModalState(() => genderFilter = 'GIRLS'),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(height: 10),

                  // Student Roster List
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.search_off_rounded, size: 40, color: muted.withValues(alpha: 0.6)),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No matching student',
                                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: headline),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Try searching by name, roll number, or admission #',
                                    style: TextStyle(fontSize: 12, color: muted),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, index) {
                              final st = filtered[index];
                              final isSelected = st.id == selectedStudent?.id;
                              final roll = (st.rollNumber ?? '-').trim();
                              final isStruckOff = st.status == 'inactive';
                              final isSlc = st.status == 'transferred' || st.status == 'graduated';

                              final tileBg = isSelected
                                  ? Color.alphaBlend(brand.withValues(alpha: isDark ? 0.16 : 0.08), surface)
                                  : surface;

                              return Material(
                                color: tileBg,
                                borderRadius: BorderRadius.circular(20),
                                child: InkWell(
                                  onTap: () {
                                    Navigator.pop(ctx, st);
                                    onSelected?.call(st);
                                  },
                                  borderRadius: BorderRadius.circular(20),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    child: Row(
                                      children: [
                                        StudentAvatar(
                                          name: st.fullName,
                                          photoUrl: st.photoUrl,
                                          gender: st.gender,
                                          radius: 22,
                                          badgeText: roll.isEmpty ? '-' : roll,
                                          badgeColor: isStruckOff
                                              ? const Color(0xFFDC2626)
                                              : (isSlc ? const Color(0xFFD97706) : brand),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                st.fullName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: headline,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'S/O ${st.fatherOrGuardianName} • Adm #${st.admissionNumber}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (isStruckOff || isSlc)
                                          Container(
                                            margin: const EdgeInsets.only(right: 6),
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: (isStruckOff
                                                      ? const Color(0xFFDC2626)
                                                      : const Color(0xFFD97706))
                                                  .withValues(alpha: isDark ? 0.22 : 0.12),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              isStruckOff ? 'Struck Off' : 'SLC',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isStruckOff
                                                    ? (isDark ? const Color(0xFFFB7185) : const Color(0xFFDC2626))
                                                    : (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)),
                                              ),
                                            ),
                                          ),
                                        if (isSelected)
                                          Container(
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              color: brand,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
                                          )
                                        else
                                          Icon(Icons.chevron_right_rounded, size: 18, color: muted.withValues(alpha: 0.6)),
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
            },
          );
        },
      );
    },
  );
}

Widget _filterPill({
  required BuildContext context,
  required String label,
  required bool selected,
  required Color color,
  required VoidCallback onTap,
}) {
  final surface = AppTheme.surface(context);
  final muted = AppTheme.muted(context);
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? color : surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? Colors.white : muted,
        ),
      ),
    ),
  );
}
