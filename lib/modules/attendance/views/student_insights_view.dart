import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/kpk_register_helper.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../../admin/admin_controller.dart';
import '../../auth/auth_controller.dart';
import '../../pdf_reports/pdf_generator_service.dart';
import '../attendance_controller.dart';
import 'student_dossier_view.dart';

/// Industry-Standard Material 3 Student Attendance Analytics View
/// unified with Royal Blue (#2563EB) and Adaptive Light & Dark Theme support.
class StudentInsightsView extends StatefulWidget {
  final int initialTabIndex;
  final bool embedInShell;
  const StudentInsightsView({
    super.key,
    this.initialTabIndex = 0,
    this.embedInShell = false,
  });

  @override
  State<StudentInsightsView> createState() => _StudentInsightsViewState();
}

class _StudentInsightsViewState extends State<StudentInsightsView> {
  final AttendanceController _attCtrl = Get.find<AttendanceController>();
  final AttendanceRepository _attRepo = Get.find<AttendanceRepository>();
  final StudentRepository _studentRepo = Get.find<StudentRepository>();

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  String _activePreset = 'week'; // 'week' | 'month' | 'last_month' | 'session' | 'custom'
  String _analyticsFilter = 'all';

  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  bool _isLoading = true;
  List<StudentPeriodStats> _studentStats = [];
  Worker? _classWorker;

  static const _cGood = AppColors.present;
  static const _cWarn = AppColors.late;
  static const _cBad = AppColors.absent;
  static const _kTabular = [ui.FontFeature.tabularFigures()];

  @override
  void initState() {
    super.initState();
    _applyPreset('week', autoLoad: false);
    _loadAnalytics();

    _classWorker = everAll([_attCtrl.selectedClass, _attCtrl.selectedSection], (_) {
      if (mounted) _loadAnalytics();
    });
  }

  @override
  void dispose() {
    _classWorker?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(String preset, {bool autoLoad = true}) {
    final now = DateTime.now();
    setState(() {
      _activePreset = preset;
      switch (preset) {
        case 'week':
          final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
          _startDate = monday;
          _endDate = now;
          break;
        case 'month':
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = now;
          break;
        case 'last_month':
          final prevMonthDate = DateTime(now.year, now.month - 1, 1);
          final lastDayOfPrevMonth = DateTime(now.year, now.month, 0);
          _startDate = prevMonthDate;
          _endDate = lastDayOfPrevMonth;
          break;
        case 'session':
          _startDate = DateTime(now.month >= 4 ? now.year : now.year - 1, 4, 1);
          _endDate = now;
          break;
      }
    });

    if (autoLoad) _loadAnalytics();
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: _startDate,
        end: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      ),
    );
    if (picked != null) {
      setState(() {
        _activePreset = 'custom';
        _startDate = picked.start;
        _endDate = picked.end;
      });
      await _loadAnalytics();
    }
  }

  Future<void> _loadAnalytics() async {
    final cls = _attCtrl.selectedClass.value;
    final sec = _attCtrl.selectedSection.value;
    if (cls == null || sec == null) {
      setState(() {
        _isLoading = false;
        _studentStats = [];
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      final auth = Get.find<AuthController>();
      final schoolId = auth.currentUser.value?.schoolId ?? 'sch_demo_gps_001';
      final startStr = DateFormat('yyyy-MM-dd').format(_startDate);
      final endStr = DateFormat('yyyy-MM-dd').format(_endDate);

      final students = await _studentRepo.getStudentsForSection(
        classId: cls.id,
        sectionId: sec.id,
        schoolId: schoolId,
      );
      final records = await _attRepo.getAttendanceForDateRange(
        schoolId: schoolId,
        classId: cls.id,
        sectionId: sec.id,
        startDate: startStr,
        endDate: endStr,
      );
      final allHolidays = await _studentRepo.getAllHolidaysForSchool(schoolId);
      final holidayKeys = allHolidays.map((h) => h.date).toSet();

      final recordsByStudent = <String, List<AttendanceRecord>>{};
      for (final r in records) {
        final dt = DateTime.tryParse(r.date);
        if (dt?.weekday == DateTime.sunday || holidayKeys.contains(r.date)) continue;
        recordsByStudent.putIfAbsent(r.studentId, () => []).add(r);
      }

      final statsList = <StudentPeriodStats>[];
      for (final s in students) {
        final parent = await _studentRepo.getParentContact(s.id);
        final sRecords = recordsByStudent[s.id] ?? [];
        sRecords.sort((a, b) => b.date.compareTo(a.date));

        final admittedMidPeriod =
            s.admissionDate.compareTo(startStr) > 0 && s.admissionDate.compareTo(endStr) <= 0;
        final eligibleDays = PdfGeneratorService.calculateEligibleInstructionalDays(
          startDate: _startDate,
          endDate: _endDate,
          holidayDateKeys: holidayKeys,
          studentAdmissionDate: admittedMidPeriod ? s.admissionDate : null,
        );
        final eligibleSessions = eligibleDays * 2;

        int p = 0, a = 0, lv = 0, lt = 0, hd = 0, units = 0;
        for (final r in sRecords) {
          final mark = KpkDayMark.fromRecord(r);
          units += mark.attendanceUnits;
          switch (r.status) {
            case 'present':
              p++;
              break;
            case 'absent':
              a++;
              break;
            case 'late':
              p++;
              lt++;
              break;
            case 'approved_leave':
              lv++;
              break;
            case 'half_day':
              hd++;
              break;
          }
        }

        int streakAbsences = 0;
        for (final r in sRecords) {
          if (r.status == 'absent') {
            streakAbsences++;
          } else {
            break;
          }
        }

        final markedDays = p + a + lv + hd;
        final unmarked = (eligibleDays - markedDays).clamp(0, eligibleDays);
        final denom = eligibleDays > 0 ? eligibleDays : 1;
        final effectivePresent = p + (hd * 0.5);
        final pct = eligibleDays > 0
            ? (effectivePresent / denom * 100.0).clamp(0.0, 100.0)
            : 0.0;

        statsList.add(
          StudentPeriodStats(
            student: s,
            parentPhone: parent?.phoneNumber,
            eligibleDays: eligibleDays,
            eligibleSessions: eligibleSessions,
            sessionUnits: units,
            presentDays: p,
            absentDays: a,
            leaveDays: lv + hd,
            lateDays: lt,
            halfDays: hd,
            unmarkedDays: unmarked,
            attendancePercentage: pct,
            consecutiveAbsentDays: streakAbsences,
            chronologicalRecords: sRecords,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _studentStats = statsList;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<StudentPeriodStats> get _filteredAnalyticsList {
    final q = _searchQuery.trim().toLowerCase();
    final list = _studentStats.where((item) {
      if (q.isNotEmpty) {
        final s = item.student;
        final match = s.fullName.toLowerCase().contains(q) ||
            s.fatherOrGuardianName.toLowerCase().contains(q) ||
            (s.rollNumber ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }

      switch (_analyticsFilter) {
        case 'streak3':
          return item.consecutiveAbsentDays >= 3;
        case 'most_absent':
          return item.absentDays > 0;
        case 'low_pct':
          return item.attendancePercentage < 75.0;
        case 'late':
          return item.lateDays > 0;
        case 'leaves':
          return item.leaveDays > 0;
        case 'perfect':
          return item.absentDays == 0 && item.attendancePercentage >= 99.0;
        case 'all':
        default:
          return true;
      }
    }).toList();

    switch (_analyticsFilter) {
      case 'streak3':
        list.sort((a, b) => b.consecutiveAbsentDays.compareTo(a.consecutiveAbsentDays));
        break;
      case 'most_absent':
        list.sort((a, b) {
          final cmp = b.absentDays.compareTo(a.absentDays);
          if (cmp != 0) return cmp;
          return a.attendancePercentage.compareTo(b.attendancePercentage);
        });
        break;
      case 'low_pct':
        list.sort((a, b) => a.attendancePercentage.compareTo(b.attendancePercentage));
        break;
      case 'late':
        list.sort((a, b) => b.lateDays.compareTo(a.lateDays));
        break;
      case 'leaves':
        list.sort((a, b) => b.leaveDays.compareTo(a.leaveDays));
        break;
      case 'perfect':
      case 'all':
      default:
        list.sort((a, b) {
          final rA = int.tryParse(a.student.rollNumber ?? '') ?? 999;
          final rB = int.tryParse(b.student.rollNumber ?? '') ?? 999;
          return rA.compareTo(rB);
        });
        break;
    }

    return list;
  }

  Color _pctColor(double pct) => pct >= 85 ? _cGood : (pct >= 75 ? _cWarn : _cBad);

  @override
  Widget build(BuildContext context) {
    final schoolName = Get.find<AdminController>().school.value?.name ?? 'School';
    final className = _attCtrl.selectedClass.value?.name ?? 'Class';
    final bgColor = AppTheme.canvas(context);
    final cardColor = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: !widget.embedInShell,
        title: Obx(() {
          final cls = _attCtrl.selectedClass.value?.name ?? 'Select class';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Student Analytics',
                style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.35, color: textPrimary),
              ),
              Text(
                cls,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textSecondary),
              ),
            ],
          );
        }),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: cardColor,
                  foregroundColor: textPrimary,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => showClassPickerSheet(context, _attCtrl),
                icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                label: const Text('Switch', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPeriodBar(context, cardColor, bgColor, borderColor, textPrimary, textSecondary),
          Expanded(
            child: AdaptiveContentContainer(
              maxWidth: 1000,
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: brand))
                  : _attCtrl.selectedClass.value == null
                      ? _emptyState(context, Icons.class_outlined, 'Select a class to see analytics.')
                      : _buildBody(context, className, schoolName, cardColor, bgColor, borderColor, textPrimary, textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodBar(
    BuildContext context,
    Color cardColor,
    Color bgColor,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final range = '${DateFormat('d MMM').format(_startDate)} – ${DateFormat('d MMM yyyy').format(_endDate)}';
    final schoolDays = _studentStats.isEmpty
        ? 0
        : _studentStats.map((s) => s.eligibleDays).reduce((a, b) => a > b ? a : b);
    final brand = AppTheme.brand(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      _periodSegment('week', 'Week', cardColor, textPrimary, textSecondary),
                      _periodSegment('month', 'Month', cardColor, textPrimary, textSecondary),
                      _periodSegment('last_month', 'Last', cardColor, textPrimary, textSecondary),
                      _periodSegment('session', 'Session', cardColor, textPrimary, textSecondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _activePreset == 'custom' ? brand : bgColor,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _pickCustomRange,
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.calendar_month_rounded,
                      size: 18,
                      color: _activePreset == 'custom' ? AppTheme.primaryCtaFg(context) : brand,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.event_rounded, size: 13, color: textSecondary),
              const SizedBox(width: 5),
              Text(
                range,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textSecondary),
              ),
              if (schoolDays > 0) ...[
                Text('  •  ', style: TextStyle(color: textSecondary)),
                Text(
                  '$schoolDays school days',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: brand),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _periodSegment(
    String key,
    String label,
    Color cardColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final selected = _activePreset == key;
    final brand = AppTheme.brand(context);
    final onBrand = AppTheme.primaryCtaFg(context);
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          _applyPreset(key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? brand : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? onBrand : textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    String className,
    String schoolName,
    Color cardColor,
    Color bgColor,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final list = _filteredAnalyticsList;
    final total = _studentStats.length;
    final atRisk = _studentStats.where((s) => s.attendancePercentage < 75.0).length;
    final streak = _studentStats.where((s) => s.consecutiveAbsentDays >= 3).length;
    final late = _studentStats.where((s) => s.lateDays > 0).length;
    final perfect = _studentStats.where((s) => s.absentDays == 0 && s.attendancePercentage >= 99.0).length;
    final avg = total == 0
        ? 0.0
        : _studentStats.fold<double>(0, (a, s) => a + s.attendancePercentage) / total;
    final brand = AppTheme.brand(context);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _summaryCard(context, avg, total, atRisk, perfect, cardColor, borderColor, textPrimary, textSecondary),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                _filterChip('all', 'All', total, brand, cardColor, borderColor, textPrimary),
                _filterChip('low_pct', 'At Risk (<75%)', atRisk, _cBad, cardColor, borderColor, textPrimary),
                if (streak > 0 || _analyticsFilter == 'streak3')
                  _filterChip('streak3', '3+ Days Absent', streak, const Color(0xFFB91C1C), cardColor, borderColor, textPrimary),
                if (late > 0 || _analyticsFilter == 'late')
                  _filterChip('late', 'Late', late, _cWarn, cardColor, borderColor, textPrimary),
                _filterChip('perfect', '100% Present', perfect, _cGood, cardColor, borderColor, textPrimary),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: TextStyle(fontSize: 13.5, color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search student or roll no...',
                  hintStyle: TextStyle(fontSize: 12.5, color: textSecondary),
                  prefixIcon: Icon(Icons.search_rounded, size: 19, color: textSecondary),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          icon: Icon(Icons.close_rounded, size: 17, color: textSecondary),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                  filled: true,
                  fillColor: cardColor,
                  contentPadding: EdgeInsets.zero,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: brand, width: 1.5),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppEmptyState(
              icon: Icons.search_off_rounded,
              badgeText: className,
              title: 'No Matching Students',
              message: 'No students match your current search or performance filter in $className.',
              compact: true,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) => _studentTile(
                context,
                list[i],
                className,
                schoolName,
                cardColor,
                borderColor,
                textPrimary,
                textSecondary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _summaryCard(
    BuildContext context,
    double avg,
    int total,
    int atRisk,
    int perfect,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final color = _pctColor(avg);
    final verdict = avg >= 85 ? 'Strong Attendance' : (avg >= 75 ? 'Needs Attention' : 'Low Attendance');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 62,
                height: 62,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (avg / 100).clamp(0.0, 1.0),
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        backgroundColor: color.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                    Text(
                      '${avg.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color, fontFeatures: _kTabular),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Class Average', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textSecondary)),
                    const SizedBox(height: 2),
                    Text(verdict, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: headlineOrColor(color, total, textPrimary))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _summaryStat('all', '$total', 'Total', AppTheme.brand(context), textSecondary),
              const SizedBox(width: 8),
              _summaryStat('low_pct', '$atRisk', 'At Risk', _cBad, textSecondary),
              const SizedBox(width: 8),
              _summaryStat('perfect', '$perfect', '100% Present', _cGood, textSecondary),
            ],
          ),
        ],
      ),
    );
  }

  Color headlineOrColor(Color color, int total, Color fallback) => total == 0 ? fallback : color;

  Widget _summaryStat(String filterKey, String value, String label, Color color, Color textSecondary) {
    final isSelected = _analyticsFilter == filterKey;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _analyticsFilter = filterKey);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isSelected ? 0.14 : 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color.withValues(alpha: 0.5) : Colors.transparent,
            ),
          ),
          child: Column(
            children: [
              Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color, fontFeatures: _kTabular)),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: textSecondary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studentTile(
    BuildContext context,
    StudentPeriodStats item,
    String className,
    String schoolName,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final s = item.student;
    final pct = item.attendancePercentage;
    final color = _pctColor(pct);
    final rel = s.gender.toLowerCase() == 'female' ? 'D/O' : 'S/O';
    final roll = (s.rollNumber ?? '').isNotEmpty ? 'Roll ${s.rollNumber} • ' : '';

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDossier(context, item, className, schoolName),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: pct < 75 ? Border.all(color: _cBad.withValues(alpha: 0.35), width: 1.2) : null,
          ),
          child: Row(
            children: [
              StudentAvatar(name: s.fullName, photoUrl: s.photoUrl, gender: s.gender, radius: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$roll$rel ${s.fatherOrGuardianName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _stat('Present', item.presentDays, _cGood, textPrimary, textSecondary),
                        _stat('Absent', item.absentDays, _cBad, textPrimary, textSecondary),
                        if (item.lateDays > 0) _stat('Late', item.lateDays, _cWarn, textPrimary, textSecondary),
                        if (item.leaveDays > 0) _stat('Leave', item.leaveDays, AppColors.leave, textPrimary, textSecondary),
                      ],
                    ),
                    if (item.consecutiveAbsentDays >= 3) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Absent ${item.consecutiveAbsentDays} days in a row',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _cBad),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: color,
                    fontFeatures: _kTabular,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18, color: textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int value, Color color, Color textPrimary, Color textSecondary) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text('$value $label', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textPrimary)),
      ],
    );
  }

  Widget _filterChip(
    String id,
    String label,
    int count,
    Color color,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
  ) {
    final selected = _analyticsFilter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _analyticsFilter = id);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? color : borderColor),
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, IconData icon, String message) {
    final textSecondary = AppTheme.muted(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: textSecondary),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  void _openDossier(
    BuildContext context,
    StudentPeriodStats stats,
    String className,
    String schoolName,
  ) {
    Get.to(
      () => StudentDossierView(
        stats: stats,
        className: className,
        schoolName: schoolName,
        startDate: _startDate,
        endDate: _endDate,
        onPhoneUpdated: _loadAnalytics,
      ),
    );
  }
}
