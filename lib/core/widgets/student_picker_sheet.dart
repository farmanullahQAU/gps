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

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surface(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    if (students.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppTheme.iconTileBg(context),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person_off_outlined, size: 20, color: muted),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No students in this class',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: headline),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Switch class to choose a student',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            if (onClassTap != null)
              TextButton(
                onPressed: onClassTap,
                style: TextButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: const Text('Change', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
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
    final roll = (current.rollNumber ?? '').trim();
    final father = current.fatherOrGuardianName.trim();
    final subtitleParts = <String>[
      if (father.isNotEmpty) 'S/O $father',
      if (roll.isNotEmpty) 'Roll #$roll',
    ];

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showStudentPickerSheet(
          context: context,
          students: students,
          selectedStudent: current,
          className: className,
          onSelected: onStudentSelected,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              StudentAvatar(
                name: current.fullName,
                photoUrl: current.photoUrl,
                gender: current.gender,
                radius: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      total > 1 ? '$label  ·  ${idx + 1}/$total' : label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      current.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: headline,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitleParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppTheme.brandSoftBg(context),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Change',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.onBrandSoftBg(context),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppTheme.onBrandSoftBg(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
