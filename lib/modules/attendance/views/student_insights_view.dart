import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/kpk_register_helper.dart';
import '../../../core/widgets/class_picker_sheet.dart';
import '../../../core/widgets/student_avatar.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../../admin/admin_controller.dart';
import '../../auth/auth_controller.dart';
import '../../pdf_reports/pdf_generator_service.dart';
import '../attendance_controller.dart';
import 'student_dossier_view.dart';

/// Professional, executive Student Attendance Intelligence & Parent WhatsApp Tracker
/// designed for Head Teachers and School Staff in Khyber Pakhtunkhwa (KPK):
///
/// Tab 1: 📊 Student Analytics
/// - Smart Period Presets: This Week (Mon–Sat), This Month, Previous Month, Full Year, Custom
/// - Executive Cockpit KPIs: Class Attendance Rate, Present Avg, Total Absences, Defaulters
/// - Essential Administrative Filters:
///   * 🚨 Most Absent (Defaulters ranked by highest absent days)
///   * ⚠️ Low Attendance (<75% KPK E&SED policy threshold)
///   * ⏰ Late Arrivals
///   * 📝 Approved Leaves
///   * ⭐ 100% Perfect Attendance
///   * 👥 All Students (By Roll No)
/// - Single-tap navigation to the comprehensive StudentDossierView
///
/// Tab 2: 💬 Parent WhatsApp Alerts
/// - Segmented by: Absentees, Chronic (<75%), Late Comers, All Parents
/// - Direct 1-tap WhatsApp parent alert with official school notification templates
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

  // Analytics Filters: 'all' | 'streak3' | 'most_absent' | 'low_pct' | 'late' | 'leaves' | 'perfect'
  String _analyticsFilter = 'all';

  // Search filter
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  bool _isLoading = true;
  List<StudentPeriodStats> _studentStats = [];
  Worker? _classWorker;

  @override
  void initState() {
    super.initState();
    // Default to "This Week" (Monday of current week to today)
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
          // Current school week starting Monday (weekday 1) to today
          final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
          _startDate = monday;
          _endDate = now;
          break;
        case 'month':
          // Current calendar month (1st of month to today)
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = now;
          break;
        case 'last_month':
          // Previous full calendar month
          final prevMonthDate = DateTime(now.year, now.month - 1, 1);
          final lastDayOfPrevMonth = DateTime(now.year, now.month, 0);
          _startDate = prevMonthDate;
          _endDate = lastDayOfPrevMonth;
          break;
        case 'session':
          // Full academic year (starting April 1)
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

        // Calculate consecutive absent days from the most recent session backward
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

  // ---------------------------------------------------------------------------
  // Tab 1 Filtered List: Analytics
  // ---------------------------------------------------------------------------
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

    // Natural administrative sorting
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

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------
  static const _cGood = Color(0xFF16A34A);
  static const _cWarn = Color(0xFFD97706);
  static const _cBad = Color(0xFFDC2626);
  static const _cBorder = Color(0xFFE2E8F0);

  Color _pctColor(double pct) => pct >= 85 ? _cGood : (pct >= 75 ? _cWarn : _cBad);

  @override
  Widget build(BuildContext context) {
    final schoolName = Get.find<AdminController>().school.value?.name ?? 'School';
    final className = _attCtrl.selectedClass.value?.name ?? 'Class';

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: !widget.embedInShell,
        title: Obx(() {
          final cls = _attCtrl.selectedClass.value?.name ?? 'Select class';
          final sec = _attCtrl.selectedSection.value?.name;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Student Analytics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(
                sec == null ? cls : '$cls · Section $sec',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFD1FAE5)),
              ),
            ],
          );
        }),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => showClassPickerSheet(context, _attCtrl),
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Class', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPeriodBar(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _attCtrl.selectedClass.value == null
                    ? _emptyState(Icons.class_outlined, 'Select a class to see analytics.')
                    : _buildBody(context, className, schoolName),
          ),
        ],
      ),
    );
  }

  // ── Period selector ────────────────────────────────────────────────────────
  Widget _buildPeriodBar() {
    final range = '${DateFormat('d MMM').format(_startDate)} – ${DateFormat('d MMM yyyy').format(_endDate)}';
    final schoolDays = _studentStats.isEmpty
        ? 0
        : _studentStats.map((s) => s.eligibleDays).reduce((a, b) => a > b ? a : b);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _periodSegment('week', 'Week'),
                      _periodSegment('month', 'Month'),
                      _periodSegment('last_month', 'Last Month'),
                      _periodSegment('session', 'Session'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _activePreset == 'custom' ? AppColors.primaryDark : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickCustomRange,
                  child: SizedBox(
                    width: 40,
                    height: 38,
                    child: Icon(
                      Icons.calendar_month_rounded,
                      size: 19,
                      color: _activePreset == 'custom' ? Colors.white : AppColors.primaryDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.event_rounded, size: 13, color: AppColors.textMuted),
              const SizedBox(width: 5),
              Text(range, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              if (schoolDays > 0) ...[
                const Text('  •  ', style: TextStyle(color: AppColors.textMuted)),
                Text('$schoolDays school days',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _periodSegment(String key, String label) {
    final selected = _activePreset == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => _applyPreset(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 1))]
                : null,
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
                  color: selected ? AppColors.primaryDark : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Body ──────────────────────────────────────────────────────────────────
  Widget _buildBody(BuildContext context, String className, String schoolName) {
    final list = _filteredAnalyticsList;
    final total = _studentStats.length;
    final atRisk = _studentStats.where((s) => s.attendancePercentage < 75.0).length;
    final streak = _studentStats.where((s) => s.consecutiveAbsentDays >= 3).length;
    final late = _studentStats.where((s) => s.lateDays > 0).length;
    final perfect = _studentStats.where((s) => s.absentDays == 0 && s.attendancePercentage >= 99.0).length;
    final avg = total == 0
        ? 0.0
        : _studentStats.fold<double>(0, (a, s) => a + s.attendancePercentage) / total;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _summaryCard(avg, total, atRisk, perfect)),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                _filterChip('all', 'All', total, AppColors.primaryDark),
                _filterChip('low_pct', 'Below 75%', atRisk, _cBad),
                _filterChip('streak3', 'Absent 3+ days', streak, const Color(0xFFB91C1C)),
                _filterChip('late', 'Late comers', late, _cWarn),
                _filterChip('perfect', 'Perfect', perfect, _cGood),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              height: 40,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search by name or roll no',
                  hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppColors.textMuted),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: EdgeInsets.zero,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _cBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _emptyState(Icons.search_off_rounded, 'No students match this filter.'),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) => _studentTile(context, list[i], className, schoolName),
            ),
          ),
      ],
    );
  }

  Widget _summaryCard(double avg, int total, int atRisk, int perfect) {
    final color = _pctColor(avg);
    final verdict = avg >= 85 ? 'Good attendance' : (avg >= 75 ? 'Needs attention' : 'Below KPK target');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cBorder),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: (avg / 100).clamp(0.0, 1.0),
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                Text('${avg.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Class average',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(verdict, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _summaryStat('$total', 'Students', AppColors.textPrimary),
                    _summaryStat('$atRisk', 'Below 75%', _cBad),
                    _summaryStat('$perfect', 'Perfect', _cGood),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryStat(String value, String label, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
          Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _studentTile(BuildContext context, StudentPeriodStats item, String className, String schoolName) {
    final s = item.student;
    final pct = item.attendancePercentage;
    final color = _pctColor(pct);
    final rel = s.gender.toLowerCase() == 'female' ? 'D/O' : 'S/O';
    final roll = (s.rollNumber ?? '').isNotEmpty ? 'Roll ${s.rollNumber}  •  ' : '';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDossier(context, item, className, schoolName),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: pct < 75 ? const Color(0xFFFECACA) : _cBorder),
          ),
          child: Row(
            children: [
              StudentAvatar(name: s.fullName, photoUrl: s.photoUrl, gender: s.gender, radius: 22),
              const SizedBox(width: 12),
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
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${pct.toStringAsFixed(0)}%',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$roll$rel ${s.fatherOrGuardianName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (pct / 100).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: color.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _stat('Present', item.presentDays, _cGood),
                        _stat('Absent', item.absentDays, _cBad),
                        if (item.lateDays > 0) _stat('Late', item.lateDays, _cWarn),
                        if (item.leaveDays > 0) _stat('Leave', item.leaveDays, const Color(0xFF0369A1)),
                      ],
                    ),
                    if (item.consecutiveAbsentDays >= 3) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, size: 13, color: _cBad),
                          const SizedBox(width: 4),
                          Text(
                            'Absent ${item.consecutiveAbsentDays} days in a row',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _cBad),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text('$label ', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        Text('$value', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
      ],
    );
  }

  Widget _filterChip(String id, String label, int count, Color color) {
    final selected = _analyticsFilter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => setState(() => _analyticsFilter = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? color : _cBorder),
          ),
          child: Text(
            '$label  $count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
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
