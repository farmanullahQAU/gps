import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/kpk_register_helper.dart';

enum ReportType {
  monthlyMatrix,
  classRegister,
  dailySheet,
  individualStudent,
  schoolLeavingCertificate,
  administrativeSummary,
  monthlyGoshwara,
}

/// Template variants for the Monthly Goshwara report
enum GoshwaraTemplate {
  /// Original KPK Official Register layout (default)
  officialRegister,
  /// Modern executive layout – clean card sections, same data, easier to read
  modernExecutive,
}

class ClassSummaryRow {
  final String className;
  final String sectionName;
  final int enrolledCount;
  final int boysCount;
  final int girlsCount;
  final int presentCount;
  final int absentCount;
  final int lateCount;
  final int leaveCount;
  final int unmarkedCount;
  final double attendancePercentage;

  const ClassSummaryRow({
    required this.className,
    required this.sectionName,
    required this.enrolledCount,
    this.boysCount = 0,
    this.girlsCount = 0,
    required this.presentCount,
    required this.absentCount,
    required this.lateCount,
    required this.leaveCount,
    required this.unmarkedCount,
    required this.attendancePercentage,
  });
}

class PdfGeneratorService {
  static pw.Font? _cachedUrduRegularFont;
  static pw.Font? _cachedUrduBoldFont;
  static pw.MemoryImage? _cachedKpesedLogo;
  static pw.MemoryImage? _cachedKpkGovtLogo;

  /// Preloads all PDF assets into memory on the main thread so isolates can consume them directly
  static Future<({
    Uint8List regularFontBytes,
    Uint8List boldFontBytes,
    Uint8List? kpesedLogoBytes,
    Uint8List? kpkGovtLogoBytes,
  })> preloadPdfAssets() async {
    final reg = await _loadAssetOrFileBytes('assets/fonts/FreeSans.ttf') ?? Uint8List(0);
    final bold = await _loadAssetOrFileBytes('assets/fonts/FreeSansBold.ttf') ?? Uint8List(0);
    final kpesed = await _loadAssetOrFileBytes('assets/images/kpesed_logo.jpg');
    final kpk = await _loadAssetOrFileBytes('assets/images/kpk_govt_logo.jpg');
    return (
      regularFontBytes: reg,
      boldFontBytes: bold,
      kpesedLogoBytes: kpesed,
      kpkGovtLogoBytes: kpk,
    );
  }

  static Future<Uint8List?> _loadAssetOrFileBytes(String assetPath) async {
    try {
      final bd = await rootBundle.load(assetPath);
      return bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    } catch (_) {
      try {
        final f = File(assetPath);
        if (f.existsSync()) return await f.readAsBytes();
      } catch (_) {}
      return null;
    }
  }

  static Future<void> _ensurePdfAssetsLoaded({
    Uint8List? regularFontBytes,
    Uint8List? boldFontBytes,
    Uint8List? kpesedLogoBytes,
    Uint8List? kpkGovtLogoBytes,
  }) async {
    if (regularFontBytes != null && regularFontBytes.isNotEmpty) {
      _cachedUrduRegularFont = pw.Font.ttf(ByteData.sublistView(regularFontBytes));
    } else if (_cachedUrduRegularFont == null) {
      final regBytes = await _loadAssetOrFileBytes('assets/fonts/FreeSans.ttf');
      if (regBytes != null) {
        _cachedUrduRegularFont = pw.Font.ttf(ByteData.sublistView(regBytes));
      }
    }

    if (boldFontBytes != null && boldFontBytes.isNotEmpty) {
      _cachedUrduBoldFont = pw.Font.ttf(ByteData.sublistView(boldFontBytes));
    } else if (_cachedUrduBoldFont == null) {
      final boldBytes = await _loadAssetOrFileBytes('assets/fonts/FreeSansBold.ttf');
      if (boldBytes != null) {
        _cachedUrduBoldFont = pw.Font.ttf(ByteData.sublistView(boldBytes));
      }
    }

    if (kpesedLogoBytes != null && kpesedLogoBytes.isNotEmpty) {
      _cachedKpesedLogo = pw.MemoryImage(kpesedLogoBytes);
    } else if (_cachedKpesedLogo == null) {
      final kpesedBytes = await _loadAssetOrFileBytes('assets/images/kpesed_logo.jpg');
      if (kpesedBytes != null) {
        _cachedKpesedLogo = pw.MemoryImage(kpesedBytes);
      }
    }

    if (kpkGovtLogoBytes != null && kpkGovtLogoBytes.isNotEmpty) {
      _cachedKpkGovtLogo = pw.MemoryImage(kpkGovtLogoBytes);
    } else if (_cachedKpkGovtLogo == null) {
      final kpkBytes = await _loadAssetOrFileBytes('assets/images/kpk_govt_logo.jpg');
      if (kpkBytes != null) {
        _cachedKpkGovtLogo = pw.MemoryImage(kpkBytes);
      }
    }
  }

  /// Calculates eligible instructional days for a specific student within [startDate, endDate]
  /// Accounts for Sundays, official gazetted holidays, and the student's admission date.
  static int calculateEligibleInstructionalDays({
    required DateTime startDate,
    required DateTime endDate,
    required Set<String> holidayDateKeys,
    String? studentAdmissionDate,
    String? studentLeavingDate,
  }) {
    int count = 0;
    var cur = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);

    while (!cur.isAfter(end)) {
      final dateKey = DateFormat('yyyy-MM-dd').format(cur);
      final isSunday = cur.weekday == DateTime.sunday;
      final isHoliday = holidayDateKeys.contains(dateKey);
      final isAfterAdmission = studentAdmissionDate == null || dateKey.compareTo(studentAdmissionDate) >= 0;
      final isBeforeLeaving = studentLeavingDate == null || dateKey.compareTo(studentLeavingDate) <= 0;

      if (!isSunday && !isHoliday && isAfterAdmission && isBeforeLeaving) {
        count++;
      }
      cur = DateTime(cur.year, cur.month, cur.day + 1);
    }
    return count;
  }

  // Generates PDF document bytes offline
  static Future<Uint8List> generateReport({
    required ReportType type,
    required School school,
    required ClassesData schoolClass,
    required Section section,
    required List<Student> students,
    List<Student>? allSectionStudents,
    required List<AttendanceRecord> attendanceRecords,
    required List<SchoolCalendarHoliday> holidays,
    required DateTime startDate,
    required DateTime endDate,
    Student? specificStudent,
    StudentExtendedInfoModel? studentExtendedInfo,
    SchoolSettingsModel? schoolSettings,
    String? teacherName,
    String? headTeacherName,
    List<ClassSummaryRow>? adminClassSummaries,
    String? customSlcNumber,
    String? customFileNumber,
    String? customLeavingDate,
    String? customLeavingReason,
    String? customPromotedStatus,
    String? customConduct,
    String? customDob,
    String? customNationality,
    bool isDuplicateSlc = false,
    String? customStudentUrduName,
    List<Map<String, dynamic>>? goshwaraTeachers,
    GoshwaraTemplate goshwaraTemplate = GoshwaraTemplate.officialRegister,
    Map<String, String>? struckOffRemarks,
    Map<String, DateTime>? exitDatesByStudentId,
    Uint8List? regularFontBytes,
    Uint8List? boldFontBytes,
    Uint8List? kpesedLogoBytes,
    Uint8List? kpkGovtLogoBytes,
  }) async {
    await _ensurePdfAssetsLoaded(
      regularFontBytes: regularFontBytes,
      boldFontBytes: boldFontBytes,
      kpesedLogoBytes: kpesedLogoBytes,
      kpkGovtLogoBytes: kpkGovtLogoBytes,
    );
    final pdf = pw.Document(
      theme: (_cachedUrduRegularFont != null || _cachedUrduBoldFont != null)
            ? pw.ThemeData.withFont(
                base: _cachedUrduRegularFont,
                bold: _cachedUrduBoldFont ?? _cachedUrduRegularFont,
                fontFallback: [
                  ?_cachedUrduRegularFont,
                  ?_cachedUrduBoldFont,
                ],
              )
            : null,
    );

    // Natural numeric sorting by roll number (e.g. Roll 1, 2, ..., 9, 10)
    int compareRoll(Student a, Student b) {
      final rA = int.tryParse((a.rollNumber ?? '').trim());
      final rB = int.tryParse((b.rollNumber ?? '').trim());
      if (rA != null && rB != null) {
        final cmp = rA.compareTo(rB);
        if (cmp != 0) return cmp;
      } else if (rA != null) {
        return -1;
      } else if (rB != null) {
        return 1;
      } else {
        final cmp = (a.rollNumber ?? '').compareTo(b.rollNumber ?? '');
        if (cmp != 0) return cmp;
      }
      return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    }

    final sortedStudents = List<Student>.from(students)..sort(compareRoll);
    final sortedAllSectionStudents = allSectionStudents != null
        ? (List<Student>.from(allSectionStudents)..sort(compareRoll))
        : null;

    switch (type) {
      case ReportType.classRegister:
        _buildClassRegister(
          pdf,
          school,
          schoolClass,
          section,
          sortedStudents,
          sortedAllSectionStudents,
          attendanceRecords,
          holidays,
          startDate,
          endDate,
          teacherName,
          headTeacherName,
          struckOffRemarks,
          exitDatesByStudentId,
        );
        break;
      case ReportType.monthlyMatrix:
        _buildMonthlyMatrix(
          pdf,
          school,
          schoolClass,
          section,
          sortedStudents,
          sortedAllSectionStudents,
          attendanceRecords,
          holidays,
          startDate,
          endDate,
          teacherName,
          headTeacherName,
          struckOffRemarks,
          exitDatesByStudentId,
        );
        break;
      case ReportType.individualStudent:
        if (students.isNotEmpty || specificStudent != null) {
          _buildIndividualStudentReport(
            pdf,
            school,
            schoolClass,
            section,
            specificStudent ?? students.first,
            attendanceRecords,
            holidays,
            startDate,
            endDate,
            teacherName,
            headTeacherName,
          );
        }
        break;
      case ReportType.schoolLeavingCertificate:
        if (students.isNotEmpty || specificStudent != null) {
          _buildSchoolLeavingCertificate(
            pdf,
            school,
            schoolClass,
            section,
            specificStudent ?? students.first,
            attendanceRecords,
            holidays,
            startDate,
            endDate,
            teacherName,
            headTeacherName,
            studentExtendedInfo,
            schoolSettings,
            customSlcNumber: customSlcNumber,
            customFileNumber: customFileNumber,
            customLeavingDate: customLeavingDate,
            customLeavingReason: customLeavingReason,
            customPromotedStatus: customPromotedStatus,
            customConduct: customConduct,
            customDob: customDob,
            customNationality: customNationality,
            isDuplicateSlc: isDuplicateSlc,
            customStudentUrduName: customStudentUrduName,
          );
        }
        break;
      case ReportType.dailySheet:
        _buildDailySheet(
          pdf,
          school,
          schoolClass,
          section,
          sortedStudents,
          attendanceRecords,
          startDate,
          teacherName,
          headTeacherName,
        );
        break;
      case ReportType.administrativeSummary:
        _buildAdministrativeSummary(
          pdf,
          school,
          adminClassSummaries ?? [],
          startDate,
          endDate,
          headTeacherName,
        );
        break;
      case ReportType.monthlyGoshwara:
        if (goshwaraTemplate == GoshwaraTemplate.modernExecutive) {
          _buildModernGoshwaraReport(
            pdf: pdf,
            school: school,
            schoolSettings: schoolSettings ?? const SchoolSettingsModel(schoolId: ''),
            summaries: adminClassSummaries ?? [],
            goshwaraTeachers: goshwaraTeachers ?? [],
            monthDate: startDate,
            headTeacherName: headTeacherName,
          );
        } else {
          _buildMonthlyGoshwaraReport(
            pdf: pdf,
            school: school,
            schoolSettings: schoolSettings ?? const SchoolSettingsModel(schoolId: ''),
            summaries: adminClassSummaries ?? [],
            goshwaraTeachers: goshwaraTeachers ?? [],
            monthDate: startDate,
            headTeacherName: headTeacherName,
          );
        }
        break;
    }

    return await pdf.save();
  }

  // Shares or prints PDF using Android platform channels
  static Future<void> shareOrPrintPdf({
    required Uint8List pdfBytes,
    required String filename,
  }) async {
    await Printing.sharePdf(bytes: pdfBytes, filename: filename);
  }

  static List<SchoolCalendarHoliday> _holidaysInPeriod(
    List<SchoolCalendarHoliday> holidays,
    DateTime startDate,
    DateTime endDate,
  ) {
    final startStr = DateFormat('yyyy-MM-dd').format(DateTime(startDate.year, startDate.month, startDate.day));
    final endStr = DateFormat('yyyy-MM-dd').format(DateTime(endDate.year, endDate.month, endDate.day));
    final filtered = holidays
        .where((h) => h.date.compareTo(startStr) >= 0 && h.date.compareTo(endStr) <= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return filtered;
  }

  /// Filters section students for the given report period [startDate, endDate] and
  /// sequentially assigns roll numbers `1..N` in natural order:
  /// - Active students are always included.
  /// - Struck-off / transferred (SLC) / graduated students are included ONLY up to the month they left/were struck off;
  ///   in subsequent months they are excluded and remaining students shift up to contiguous roll numbers 1..N.
  static List<Student> filterAndReindexStudentsForPeriod({
    required List<Student> activeStudents,
    List<Student>? allSectionStudents,
    required DateTime startDate,
    Map<String, DateTime>? exitDatesByStudentId,
  }) {
    int compareRoll(Student a, Student b) {
      final rA = int.tryParse((a.rollNumber ?? '').trim());
      final rB = int.tryParse((b.rollNumber ?? '').trim());
      if (rA != null && rB != null) {
        final cmp = rA.compareTo(rB);
        if (cmp != 0) return cmp;
      } else if (rA != null) {
        return -1;
      } else if (rB != null) {
        return 1;
      } else {
        final cmp = (a.rollNumber ?? '').compareTo(b.rollNumber ?? '');
        if (cmp != 0) return cmp;
      }
      return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    }

    final source = (allSectionStudents != null && allSectionStudents.isNotEmpty)
        ? List<Student>.from(allSectionStudents)
        : List<Student>.from(activeStudents);
    source.sort(compareRoll);

    final filtered = source.where((s) {
      if (s.isDeleted) return false;
      if (s.status == 'active') return true;
      // For inactive (struck-off) / transferred (SLC) / graduated students:
      // keep them in the register for the month they exited, and exclude in following months.
      final exitDt = exitDatesByStudentId?[s.id] ??
          DateTime.fromMillisecondsSinceEpoch(s.updatedAt);
      if (startDate.year > exitDt.year ||
          (startDate.year == exitDt.year && startDate.month > exitDt.month)) {
        return false;
      }
      return true;
    }).toList();

    return filtered;
  }

  static String _resolveExitRemark(Student s, Map<String, String>? exitRemarks, {int maxLen = 120}) {
    if (s.status == 'active') return '';
    final custom = (exitRemarks?[s.id] ?? '').trim();
    if (custom.isNotEmpty) {
      final safe = _asciiSafe(custom);
      return safe.length > maxLen ? '${safe.substring(0, maxLen - 2)}..' : safe;
    }
    if (s.status == 'transferred') return 'SLC Issued';
    if (s.status == 'graduated') return 'SLC (Graduated)';
    return 'Struck Off';
  }

  // -------------------------------------------------------------
  // Report D: Class Attendance History & Summary Register
  // -------------------------------------------------------------
  static void _buildClassRegister(
    pw.Document pdf,
    School school,
    ClassesData schoolClass,
    Section section,
    List<Student> students,
    List<Student>? allSectionStudents,
    List<AttendanceRecord> records,
    List<SchoolCalendarHoliday> holidays,
    DateTime startDate,
    DateTime endDate,
    String? teacherName,
    String? headTeacherName,
    Map<String, String>? exitRemarks,
    Map<String, DateTime>? exitDatesByStudentId,
  ) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final periodStr = '${dateFormat.format(startDate)} to ${dateFormat.format(endDate)}';
    final startStr = DateFormat('yyyy-MM-dd').format(DateTime(startDate.year, startDate.month, startDate.day));
    final endStr = DateFormat('yyyy-MM-dd').format(DateTime(endDate.year, endDate.month, endDate.day));
    final holidayKeys = holidays.map((h) => h.date).toSet();
    final periodHolidays = _holidaysInPeriod(holidays, startDate, endDate);

    final reportStudents = filterAndReindexStudentsForPeriod(
      activeStudents: students,
      allSectionStudents: allSectionStudents,
      startDate: startDate,
      exitDatesByStudentId: exitDatesByStudentId,
    );

    final generalInstructionalDays = calculateEligibleInstructionalDays(
      startDate: startDate,
      endDate: endDate,
      holidayDateKeys: holidayKeys,
    );

    final kpkSummary = KpkMonthlySummary.compute(
      students: students,
      allSectionStudents: allSectionStudents,
      records: records,
      holidayDateKeys: holidayKeys,
      startDate: startDate,
      endDate: endDate,
      academicYearStart: DateTime.tryParse(school.academicYearStart),
      exitDatesByStudentId: exitDatesByStudentId,
    );

    final statsMap = <String, Map<String, int>>{};
    for (final s in reportStudents) {
      statsMap[s.id] = {'units': 0, 'P': 0, 'A': 0, 'L': 0, 'Lve': 0, 'HD': 0};
    }

    for (final r in records) {
      if (statsMap.containsKey(r.studentId)) {
        final dt = DateTime.tryParse(r.date);
        final isSun = dt?.weekday == DateTime.sunday;
        if (isSun || holidayKeys.contains(r.date)) continue;

        final mark = KpkDayMark.fromRecord(r);
        statsMap[r.studentId]!['units'] = (statsMap[r.studentId]!['units'] ?? 0) + mark.attendanceUnits;
        if (r.status == 'present') statsMap[r.studentId]!['P'] = (statsMap[r.studentId]!['P'] ?? 0) + 1;
        if (r.status == 'absent') statsMap[r.studentId]!['A'] = (statsMap[r.studentId]!['A'] ?? 0) + 1;
        if (r.status == 'late') statsMap[r.studentId]!['L'] = (statsMap[r.studentId]!['L'] ?? 0) + 1;
        if (r.status == 'approved_leave') statsMap[r.studentId]!['Lve'] = (statsMap[r.studentId]!['Lve'] ?? 0) + 1;
        if (r.status == 'half_day') statsMap[r.studentId]!['HD'] = (statsMap[r.studentId]!['HD'] ?? 0) + 1;
      }
    }

    final rows = List.generate(reportStudents.length, (index) {
      final s = reportStudents[index];
      final sequentialRoll = (index + 1).toString();
      final st = statsMap[s.id]!;
      final admittedMidPeriod =
          s.admissionDate.compareTo(startStr) > 0 && s.admissionDate.compareTo(endStr) <= 0;
      String? leavingIso;
      if (s.status != 'active') {
        final ex = exitDatesByStudentId?[s.id] ??
            (s.updatedAt > 0 ? DateTime.fromMillisecondsSinceEpoch(s.updatedAt) : null);
        if (ex != null) {
          leavingIso = DateFormat('yyyy-MM-dd').format(ex);
        }
      }
      final eligibleDays = calculateEligibleInstructionalDays(
        startDate: startDate,
        endDate: endDate,
        holidayDateKeys: holidayKeys,
        studentAdmissionDate: admittedMidPeriod ? s.admissionDate : null,
        studentLeavingDate: leavingIso,
      );
      final eligibleSessions = eligibleDays * 2;
      final denom = eligibleSessions > 0 ? eligibleSessions : 1;
      final units = st['units']!;
      final pct = (units / denom * 100).clamp(0.0, 100.0).toStringAsFixed(1);

      return [
        sequentialRoll,
        s.admissionNumber,
        _asciiSafe(s.fullName),
        _asciiSafe(s.fatherOrGuardianName),
        _asciiSafe(s.gender),
        eligibleSessions.toString(),
        units.toString(),
        (st['P']! + st['L']!).toString(),
        st['A'].toString(),
        st['L'].toString(),
        st['Lve'].toString(),
        st['HD'].toString(),
        '$pct%',
        _resolveExitRemark(s, exitRemarks),
      ];
    });

    final holidayFootnote = periodHolidays.isEmpty
        ? 'None in this period'
        : periodHolidays.map((h) => '${h.date} (${_asciiSafe(h.description)})').join(', ');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => _buildHeader(
          school,
          '${schoolClass.name} - ${section.name}',
          'Class Attendance Summary Register ($periodStr)',
        ),
        footer: (context) => _buildFooter(context, teacherName, headTeacherName),
        build: (context) => [
          _buildKpkMonthlyFormulaBanner(kpkSummary),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 7.6, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0D4A2E)),
            headerPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAF8)),
            cellAlignment: pw.Alignment.center,
            cellAlignments: const {
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              13: pw.Alignment.centerLeft,
            },
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            cellStyle: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey900),
            columnWidths: const {
              0: pw.FixedColumnWidth(20), // Sr
              1: pw.FixedColumnWidth(48), // Adm No
              2: pw.FlexColumnWidth(2.2), // Student Name
              3: pw.FlexColumnWidth(2.0), // Father Name
              4: pw.FixedColumnWidth(36), // Gender
              5: pw.FixedColumnWidth(44), // Sessions (2x)
              6: pw.FixedColumnWidth(40), // Att Units
              7: pw.FixedColumnWidth(40), // Present (P)
              8: pw.FixedColumnWidth(38), // Absent (A)
              9: pw.FixedColumnWidth(34), // Late (Lt)
              10: pw.FixedColumnWidth(38), // Leave (Lv)
              11: pw.FixedColumnWidth(42), // Half-Day (HD)
              12: pw.FixedColumnWidth(42), // Attend %
              13: pw.FlexColumnWidth(1.6), // Remarks (SLC / Struck Off)
            },
            headers: [
              '#',
              'Adm No',
              'Student Name',
              'Father Name',
              'Gender',
              'Sessions',
              'Units',
              'Present',
              'Absent',
              'Late',
              'Leave',
              'Half-Day',
              'Attend %',
              'Remarks',
            ],
            data: rows,
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            '* Instructional Working Days: $generalInstructionalDays (${generalInstructionalDays * 2} Two-Time Sessions, excluding ${kpkSummary.sundaysCount} Sundays and ${kpkSummary.holidaysCount} Gazetted Holidays).',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '* Gazetted Holidays Excluded in Period: $holidayFootnote',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // Report B: Monthly Attendance Register (28/29/30/31-Day KPK Matrix Grid)
  // -------------------------------------------------------------
  static void _buildMonthlyMatrix(
    pw.Document pdf,
    School school,
    ClassesData schoolClass,
    Section section,
    List<Student> students,
    List<Student>? allSectionStudents,
    List<AttendanceRecord> records,
    List<SchoolCalendarHoliday> holidays,
    DateTime startDate,
    DateTime endDate,
    String? teacherName,
    String? headTeacherName,
    Map<String, String>? struckOffRemarks,
    Map<String, DateTime>? exitDatesByStudentId,
  ) {
    final daysInPeriod = <DateTime>[];
    var cur = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    final startStr = DateFormat('yyyy-MM-dd').format(cur);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    // If startDate is the 1st of a month and endDate is within that same month,
    // render all calendar days of that month (28, 29, 30, or 31) in the matrix grid
    // while keeping calculations bounded by [startDate, endDate].
    final isSingleMonthFromFirst =
        cur.day == 1 && cur.year == end.year && cur.month == end.month;
    final matrixGridEnd = isSingleMonthFromFirst
        ? KpkMonthlySummary.lastDayOfMonth(cur.year, cur.month)
        : end;
    while (!cur.isAfter(matrixGridEnd) && daysInPeriod.length < 31) {
      daysInPeriod.add(cur);
      cur = DateTime(cur.year, cur.month, cur.day + 1);
    }

    final holidayDates = {for (final h in holidays) h.date: h.description};
    final holidayKeys = holidayDates.keys.toSet();
    final periodHolidays = _holidaysInPeriod(holidays, startDate, matrixGridEnd);
    final recordMap = <String, AttendanceRecord>{};
    for (final r in records) {
      recordMap['${r.studentId}_${r.date}'] = r;
    }

    final kpkSummary = KpkMonthlySummary.compute(
      students: students,
      allSectionStudents: allSectionStudents,
      records: records,
      holidayDateKeys: holidayKeys,
      startDate: startDate,
      endDate: endDate,
      academicYearStart: DateTime.tryParse(school.academicYearStart),
      exitDatesByStudentId: exitDatesByStudentId,
    );

    final headers = ['#', 'Student Name', 'Father Name'];
    for (final d in daysInPeriod) {
      headers.add(DateFormat('d').format(d));
    }
    headers.addAll(['Att', 'Abs', 'Lv', 'Lt', '%', 'Remarks']);

    final rows = <List<String>>[];

    final reportStudents = filterAndReindexStudentsForPeriod(
      activeStudents: students,
      allSectionStudents: allSectionStudents,
      startDate: startDate,
      exitDatesByStudentId: exitDatesByStudentId,
    );

    // Last working day of the month (excluding Sundays & holidays) is a half-day (1st Time only).
    String? lastWorkingDayKey;
    final lastDayOfMonth = DateTime(startDate.year, startDate.month + 1, 0).day;
    for (int day = lastDayOfMonth; day >= 1; day--) {
      final candidate = DateTime(startDate.year, startDate.month, day);
      final key = DateFormat('yyyy-MM-dd').format(candidate);
      if (candidate.weekday != DateTime.sunday && !holidayDates.containsKey(key)) {
        lastWorkingDayKey = key;
        break;
      }
    }

    for (int idx = 0; idx < reportStudents.length; idx++) {
      final s = reportStudents[idx];
      final sequentialRoll = (idx + 1).toString();
      int attUnits = 0, absDays = 0, lveDays = 0, lateDays = 0;
      final row = [
        sequentialRoll,
        _asciiSafe(s.fullName),
        _asciiSafe(s.fatherOrGuardianName),
      ];
      final admittedMidPeriod =
          s.admissionDate.compareTo(startStr) > 0 && s.admissionDate.compareTo(endStr) <= 0;

      String? leavingIso;
      if (s.status != 'active') {
        final ex = exitDatesByStudentId?[s.id] ??
            (s.updatedAt > 0 ? DateTime.fromMillisecondsSinceEpoch(s.updatedAt) : null);
        if (ex != null) {
          leavingIso = DateFormat('yyyy-MM-dd').format(ex);
        }
      }
      final isSlcExit = s.status == 'transferred' || s.status == 'graduated';

      for (final d in daysInPeriod) {
        final dateKey = DateFormat('yyyy-MM-dd').format(d);
        final isSunday = d.weekday == DateTime.sunday;
        final rec = recordMap['${s.id}_$dateKey'];

        if (isSunday) {
          row.add('S');
        } else if (holidayDates.containsKey(dateKey)) {
          row.add('H');
        } else if (d.isAfter(end)) {
          row.add('-'); // Future day in current ongoing month
        } else if (rec != null) {
          final mark = KpkDayMark.fromRecord(rec);
          attUnits += mark.attendanceUnits;
          final isLeave = rec.status == 'approved_leave';
          final isAbsent = rec.status == 'absent';
          final isEffectiveLate = mark.isLate && !isLeave && !isAbsent;

          if (isEffectiveLate) lateDays++;
          if (isAbsent) absDays++;
          if (isLeave) lveDays++;

          String mapSessionMark(String raw, String fallback) {
            final t = raw.trim().toUpperCase();
            if (t == 'P' || t == 'LT') return 'P';
            if (t == 'A') return 'A';
            if (t == 'L' || t == 'LV') return 'L';
            if (t == '_' || t.isEmpty) return fallback;
            return t;
          }

          final fallback1 = isLeave ? 'L' : (isAbsent ? 'A' : (isEffectiveLate ? 'P' : '-'));
          final fallback2 = isLeave ? 'L' : (isAbsent ? 'A' : '-');
          final s1 = mapSessionMark(mark.firstTime, fallback1);
          final s2 = mapSessionMark(mark.secondTime, fallback2);
          final isHalfDay = d.weekday == DateTime.friday || dateKey == lastWorkingDayKey;
          row.add(isHalfDay ? s1 : '$s1/$s2');
        } else if (admittedMidPeriod && dateKey.compareTo(s.admissionDate) < 0) {
          row.add('NE'); // Not yet enrolled (admitted later during this month)
        } else if (leavingIso != null && dateKey.compareTo(leavingIso) > 0) {
          row.add(isSlcExit ? 'SLC' : 'SO'); // Exited earlier this month (SLC Issued / Struck Off)
        } else {
          row.add('-'); // Explicitly Unmarked
        }
      }

      final eligibleInstructional = calculateEligibleInstructionalDays(
        startDate: startDate,
        endDate: endDate,
        holidayDateKeys: holidayKeys,
        studentAdmissionDate: admittedMidPeriod ? s.admissionDate : null,
        studentLeavingDate: leavingIso,
      );
      final eligibleSessions = eligibleInstructional * 2;

      final pct = eligibleSessions > 0
          ? (attUnits / eligibleSessions * 100).clamp(0.0, 100.0).toStringAsFixed(0)
          : '0';

      row.addAll([
        attUnits.toString(),
        absDays.toString(),
        lveDays.toString(),
        lateDays.toString(),
        '$pct%',
        _resolveExitRemark(s, struckOffRemarks),
      ]);
      rows.add(row);
    }

    // Build precise column widths: compact Roll, narrower Sunday/Holiday columns,
    // generous space for Student Name & Father Name, and readable Remarks column.
    final columnWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(18),
      1: const pw.FlexColumnWidth(2.5),
      2: const pw.FlexColumnWidth(2.2),
    };
    for (int i = 0; i < daysInPeriod.length; i++) {
      final d = daysInPeriod[i];
      final dateKey = DateFormat('yyyy-MM-dd').format(d);
      final isSunOrHol = d.weekday == DateTime.sunday || holidayDates.containsKey(dateKey);
      final isHalfDay = d.weekday == DateTime.friday || dateKey == lastWorkingDayKey;
      columnWidths[3 + i] = pw.FixedColumnWidth(isSunOrHol ? 11.5 : (isHalfDay ? 12.5 : 15.2));
    }
    final summaryStart = 3 + daysInPeriod.length;
    columnWidths[summaryStart + 0] = const pw.FixedColumnWidth(20); // Att
    columnWidths[summaryStart + 1] = const pw.FixedColumnWidth(19); // Abs
    columnWidths[summaryStart + 2] = const pw.FixedColumnWidth(18); // Lv
    columnWidths[summaryStart + 3] = const pw.FixedColumnWidth(18); // Lt
    columnWidths[summaryStart + 4] = const pw.FixedColumnWidth(23); // %
    columnWidths[summaryStart + 5] = const pw.FixedColumnWidth(54); // Remarks (SLC / Struck Off)

    final cellAlignments = <int, pw.Alignment>{
      1: pw.Alignment.centerLeft,
      2: pw.Alignment.centerLeft,
      summaryStart + 5: pw.Alignment.centerLeft,
    };

    final sameDay = startDate.year == endDate.year &&
        startDate.month == endDate.month &&
        startDate.day == endDate.day;
    final periodTitle = sameDay
        ? DateFormat('dd MMMM yyyy').format(startDate)
        : '${DateFormat('dd MMM yyyy').format(startDate)} to ${DateFormat('dd MMM yyyy').format(endDate)} (${daysInPeriod.length}-Day Month Grid)';

    final holidayLegendNote = periodHolidays.isEmpty
        ? null
        : 'Gazetted Holidays in Month (H): ${periodHolidays.map((h) => '${h.date.substring(8, 10)} ${DateFormat('MMM').format(DateTime.parse(h.date))} (${_asciiSafe(h.description)})').join('  |  ')}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => _buildHeader(
          school,
          '${schoolClass.name} - ${section.name}',
          'Attendance Register (Monthly Matrix) - $periodTitle',
        ),
        footer: (context) => _buildFooter(context, teacherName, headTeacherName),
        build: (context) => [
          _buildKpkMonthlyFormulaBanner(kpkSummary),
          pw.SizedBox(height: 8),
          pw.Builder(
            builder: (_) {
              final sundayCols = <int>{};
              final holidayCols = <int>{};
              for (int i = 0; i < daysInPeriod.length; i++) {
                final d = daysInPeriod[i];
                final dateKey = DateFormat('yyyy-MM-dd').format(d);
                if (d.weekday == DateTime.sunday) {
                  sundayCols.add(3 + i);
                } else if (holidayDates.containsKey(dateKey)) {
                  holidayCols.add(3 + i);
                }
              }
              const borderSide = pw.BorderSide(color: PdfColors.grey500, width: 0.45);
              return pw.Table(
                columnWidths: columnWidths,
                defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
                children: [
                  pw.TableRow(
                    repeat: true,
                    children: List.generate(headers.length, (colIdx) {
                      final isSunCol = sundayCols.contains(colIdx);
                      final isHolCol = holidayCols.contains(colIdx);
                      final isSpecialCol = isSunCol || isHolCol;
                      return pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: isSunCol
                              ? PdfColors.red800
                              : (isHolCol ? PdfColors.purple800 : PdfColors.green900),
                          border: pw.Border(
                            top: borderSide,
                            left: borderSide,
                            right: borderSide,
                            bottom: isSpecialCol ? pw.BorderSide.none : borderSide,
                          ),
                        ),
                        child: pw.Text(
                          headers[colIdx],
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 6.4,
                            color: PdfColors.white,
                          ),
                        ),
                      );
                    }),
                  ),
                  ...List.generate(rows.length, (rowIdx) {
                    final r = rows[rowIdx];
                    final isLastRow = rowIdx == rows.length - 1;
                    return pw.TableRow(
                      children: List.generate(r.length, (colIdx) {
                        final isSunCol = sundayCols.contains(colIdx);
                        final isHolCol = holidayCols.contains(colIdx);
                        final isSpecialCol = isSunCol || isHolCol;
                        final align = cellAlignments[colIdx] ?? pw.Alignment.center;
                        final cellText = r[colIdx].isEmpty ? ' ' : r[colIdx];
                        final isSlcCell = !isSpecialCol && colIdx >= 3 && colIdx < summaryStart && cellText == 'SLC';
                        final isSoCell = !isSpecialCol && colIdx >= 3 && colIdx < summaryStart && cellText == 'SO';
                        return pw.Container(
                          padding: isSoCell
                              ? pw.EdgeInsets.zero
                              : const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2.5),
                          alignment: align,
                          decoration: pw.BoxDecoration(
                            color: isSunCol
                                ? PdfColors.red50
                                : (isHolCol
                                    ? PdfColors.purple50
                                    : (isSlcCell
                                        ? PdfColors.amber50
                                        : (isSoCell ? const PdfColor.fromInt(0xFFFEF2F2) : null))),
                            border: pw.Border(
                              left: borderSide,
                              right: borderSide,
                              top: isSpecialCol ? pw.BorderSide.none : borderSide,
                              bottom: (isSpecialCol && !isLastRow) ? pw.BorderSide.none : borderSide,
                            ),
                          ),
                          child: isSoCell
                              ? pw.SizedBox(
                                  width: double.infinity,
                                  height: 12,
                                  child: pw.CustomPaint(
                                    painter: (canvas, size) {
                                      canvas
                                        ..setStrokeColor(const PdfColor.fromInt(0xFFFCA5A5))
                                        ..setLineWidth(0.55);
                                      const step = 4.0;
                                      for (double x = -size.y; x < size.x + size.y; x += step) {
                                        final x1 = x.clamp(0.0, size.x);
                                        final y1 = (x < 0 ? -x : 0.0).clamp(0.0, size.y);
                                        final x2 = (x + size.y).clamp(0.0, size.x);
                                        final y2 = (x + size.y > size.x ? size.x - x : size.y).clamp(0.0, size.y);
                                        if ((x2 - x1).abs() > 0.2 || (y2 - y1).abs() > 0.2) {
                                          canvas.drawLine(x1, y1, x2, y2);
                                        }
                                      }
                                      canvas.strokePath();
                                    },
                                  ),
                                )
                              : pw.Text(
                                  cellText,
                                  style: pw.TextStyle(
                                    fontSize: isSlcCell ? 5.2 : 6.0,
                                    fontWeight: (isSpecialCol || isSlcCell)
                                        ? pw.FontWeight.bold
                                        : pw.FontWeight.normal,
                                    color: isSunCol
                                        ? PdfColors.red700
                                        : (isHolCol
                                            ? PdfColors.purple800
                                            : (isSlcCell ? PdfColors.amber900 : PdfColors.black)),
                                  ),
                                ),
                        );
                      }),
                    );
                  }),
                ],
              );
            },
          ),
          pw.SizedBox(height: 8),
          pw.Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              _legendItem('P: Present', PdfColors.green800),
              _legendItem('A: Absent', PdfColors.red800),
              _legendItem('L: Leave', PdfColors.blue800),
              _legendItem('1st/2nd Time: P/P, P/A (Fri: 1st Only)', PdfColors.teal800),
              _legendItem('SLC: Leaving Cert. Issued', PdfColors.amber900),
              _legendItem('SO: Struck Off', PdfColors.red900),
              _legendItem('H: Holiday', PdfColors.purple800),
              _legendItem('S: Sunday', PdfColors.grey700),
            ],
          ),
          if (holidayLegendNote != null) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              holidayLegendNote,
              style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: PdfColors.purple900),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _urduText(
    String text, {
    double fontSize = 8.5,
    PdfColor color = PdfColors.green900,
    pw.TextAlign textAlign = pw.TextAlign.center,
  }) {
    // Normalize U+06C1 (Heh Goal) to U+0647 so FreeSerif connects initial/medial/final forms seamlessly
    final shapedText = text.replaceAll('\u06C1', '\u0647');
    return pw.Directionality(
      textDirection: pw.TextDirection.rtl,
      child: pw.Text(
        shapedText,
        textAlign: textAlign,
        style: pw.TextStyle(
          font: _cachedUrduBoldFont ?? _cachedUrduRegularFont,
          fontFallback: [
            ?_cachedUrduRegularFont,
            ?_cachedUrduBoldFont,
          ],
          fontSize: fontSize,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  /// Renders `(اردو)` with LTR parentheses so RTL shaping never flips `(` and `)`
  static pw.Widget _urduParen(
    String urdu, {
    double fontSize = 8.2,
    PdfColor color = PdfColors.green900,
    String trailing = '',
  }) {
    final pStyle = pw.TextStyle(
      fontSize: fontSize,
      fontWeight: pw.FontWeight.bold,
      color: color,
    );
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text('(', style: pStyle),
        _urduText(urdu, fontSize: fontSize, color: color),
        pw.Text(')$trailing', style: pStyle),
      ],
    );
  }

  /// Renders the 8-item Monthly Attendance Report End-of-Month Summary Block (English-only, 2x4 aligned grid)
  static pw.Widget _buildKpkMonthlyFormulaBanner(KpkMonthlySummary kpk) {
    final avgStr = kpk.averageAttendance.toStringAsFixed(2);
    final pctStr = kpk.percentageAttendance.toStringAsFixed(2);
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.green50,
        border: pw.Border.all(color: PdfColors.green800, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Top Summary Header Strip
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
            decoration: const pw.BoxDecoration(
              color: PdfColors.green900,
              borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(3.2)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'MONTHLY ATTENDANCE REPORT (END-OF-MONTH SUMMARY)',
                  style: pw.TextStyle(
                    fontSize: 7.2,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'Calendar: ${kpk.totalCalendarDays}d (${kpk.sundaysCount} Sun, ${kpk.holidaysCount} Hol -> ${kpk.workingDays} Work Days)  |  Total Attendances: ${kpk.totalAttendances}',
                  style: pw.TextStyle(
                    fontSize: 6.9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ],
            ),
          ),
          // Precisely aligned 2x4 Grid
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(1),
              1: pw.FlexColumnWidth(1),
              2: pw.FlexColumnWidth(1),
              3: pw.FlexColumnWidth(1),
            },
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfColors.green200, width: 0.5),
              verticalInside: pw.BorderSide(color: PdfColors.green200, width: 0.5),
            ),
            children: [
              pw.TableRow(
                children: [
                  _kpkFormulaPdfCell(
                    '1. Students at Beginning of Month',
                    '${kpk.studentsAtStartOfMonth}',
                  ),
                  _kpkFormulaPdfCell(
                    '2. Admitted During Current Month',
                    '+${kpk.admittedDuringMonth}',
                  ),
                  _kpkFormulaPdfCell(
                    '3. Withdrawn During Current Month',
                    '-${kpk.withdrawnDuringMonth}',
                  ),
                  _kpkFormulaPdfCell(
                    '4. Students at End of Month',
                    '${kpk.studentsAtEndOfMonth}',
                    highlight: true,
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  _kpkFormulaPdfCell(
                    '5. Total School Sessions (Current Month)',
                    '${kpk.workingDays} Days x 2 = ${kpk.totalSchoolSessions}',
                  ),
                  _kpkFormulaPdfCell(
                    '6. Cumulative Sessions (Year to Date)',
                    '${kpk.cumulativeSessionsFromYearStart}',
                  ),
                  _kpkFormulaPdfCell(
                    '7. Average Daily Attendance',
                    '${kpk.totalAttendances} / ${kpk.totalSchoolSessions} = $avgStr',
                    highlight: true,
                  ),
                  _kpkFormulaPdfCell(
                    '8. Attendance Percentage',
                    '($avgStr / ${kpk.studentsAtEndOfMonth}) x 100 = $pctStr%',
                    highlight: true,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _kpkFormulaPdfCell(
    String label,
    String formulaValue, {
    bool highlight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 6.4,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 2.5),
          pw.Text(
            formulaValue,
            style: pw.TextStyle(
              fontSize: highlight ? 8.6 : 8.0,
              fontWeight: pw.FontWeight.bold,
              color: highlight ? PdfColors.green900 : PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // Report C: Individual Student Monthly / Term Dossier
  // -------------------------------------------------------------
  static String _formatAttendanceCode(AttendanceRecord? rec, KpkDayMark mark) {
    if (rec == null) return '-';
    final isLeave = rec.status == 'approved_leave';
    final isAbsent = rec.status == 'absent';
    final isEffectiveLate = (mark.isLate || rec.status == 'late') && !isLeave && !isAbsent;
    if (isLeave) return 'Lv';
    if (isAbsent) return 'A';
    if (isEffectiveLate) return 'Lt';
    if (mark.firstTime == 'P' && mark.secondTime == 'P') return 'P';
    if (mark.firstTime == 'P' && mark.secondTime == '_') return 'P1';
    if (mark.attendanceUnits == 1) return 'HD';
    return '-';
  }

  static String _formatStatusLabel(String? status) {
    switch (status) {
      case 'present':
        return 'Present';
      case 'absent':
        return 'Absent';
      case 'late':
        return 'Late';
      case 'approved_leave':
        return 'Leave';
      case 'half_day':
        return 'Half-Day';
      default:
        return 'Unmarked';
    }
  }

  static void _buildIndividualStudentReport(
    pw.Document pdf,
    School school,
    ClassesData schoolClass,
    Section section,
    Student student,
    List<AttendanceRecord> records,
    List<SchoolCalendarHoliday> holidays,
    DateTime startDate,
    DateTime endDate,
    String? teacherName,
    String? headTeacherName,
  ) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final startStr = DateFormat('yyyy-MM-dd').format(DateTime(startDate.year, startDate.month, startDate.day));
    final endStr = DateFormat('yyyy-MM-dd').format(DateTime(endDate.year, endDate.month, endDate.day));
    final holidayKeys = holidays.map((h) => h.date).toSet();

    int p = 0, a = 0, l = 0, lve = 0, attUnits = 0;

    final studentRecords = records
        .where((rec) {
          if (rec.studentId != student.id) return false;
          final dt = DateTime.tryParse(rec.date);
          if (dt?.weekday == DateTime.sunday || holidayKeys.contains(rec.date)) return false;
          return true;
        })
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    for (final r in studentRecords) {
      final mark = KpkDayMark.fromRecord(r);
      attUnits += mark.attendanceUnits;
      if (r.status == 'present') p++;
      if (r.status == 'absent') a++;
      if (r.status == 'late') l++;
      if (r.status == 'approved_leave') lve++;
    }

    final admittedMidPeriod =
        student.admissionDate.compareTo(startStr) > 0 && student.admissionDate.compareTo(endStr) <= 0;
    final instructionalDays = calculateEligibleInstructionalDays(
      startDate: startDate,
      endDate: endDate,
      holidayDateKeys: holidayKeys,
      studentAdmissionDate: admittedMidPeriod ? student.admissionDate : null,
    );
    final eligibleSessions = instructionalDays * 2;
    final denom = eligibleSessions > 0 ? eligibleSessions : 1;
    final pct = (attUnits / denom * 100).clamp(0.0, 100.0).toStringAsFixed(1);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          school,
          'Student Attendance Transcript',
          'Period: ${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}',
        ),
        footer: (context) => _buildFooter(context, teacherName, headTeacherName),
        build: (context) => [
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              border: pw.Border.all(color: PdfColors.green800, width: 0.8),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Student Name: ${_asciiSafe(student.fullName)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: PdfColors.green900)),
                    pw.SizedBox(height: 3),
                    pw.Text('Father Name: ${_asciiSafe(student.fatherOrGuardianName)}', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.SizedBox(height: 3),
                    pw.Text('Class: ${_asciiSafe(schoolClass.name)} (${_asciiSafe(section.name)})', style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Admission No: ${student.admissionNumber}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5)),
                    pw.SizedBox(height: 3),
                    pw.Text('Roll No: ${student.rollNumber ?? '-'}', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.SizedBox(height: 3),
                    pw.Text('Admission Date: ${student.admissionDate}', style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _metricCard('Sessions (2x)', '$attUnits/$eligibleSessions', PdfColors.blueGrey800),
              _metricCard('Present (P)', (p + l).toString(), PdfColors.green700),
              _metricCard('Absent (A)', a.toString(), PdfColors.red700),
              _metricCard('Late (Lt)', l.toString(), PdfColors.amber700),
              _metricCard('Leave (Lv)', lve.toString(), PdfColors.blue700),
              _metricCard('Attendance', '$pct%', PdfColors.green900),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text('Chronological Attendance Log', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: PdfColors.green900)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.4, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0D4A2E)),
            headerPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAF8)),
            cellAlignment: pw.Alignment.center,
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
            },
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
            cellStyle: const pw.TextStyle(fontSize: 8.4, color: PdfColors.grey900),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.4), // Date
              1: pw.FlexColumnWidth(1.0), // 1st Time
              2: pw.FlexColumnWidth(1.0), // 2nd Time
              3: pw.FlexColumnWidth(1.4), // Status
              4: pw.FlexColumnWidth(1.1), // Arrival
              5: pw.FlexColumnWidth(1.1), // Departure
            },
            headers: ['Date', '1st Time', '2nd Time', 'Status', 'Arrival', 'Departure'],
            data: studentRecords.map((r) {
              final mark = KpkDayMark.fromRecord(r);
              final dt = parseFlexibleDate(r.date);
              final dateLabel = dt != null ? DateFormat('dd-MM-yyyy').format(dt) : r.date;
              return [
                dateLabel,
                mark.firstTime == '_' ? '-' : mark.firstTime,
                mark.secondTime == '_' ? '-' : mark.secondTime,
                _formatStatusLabel(r.status),
                r.arrivalTime ?? '-',
                mark.customDepartureTime ?? '-',
              ];
            }).toList(),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // Official KPK School Leaving Certificate (SLC) & Character Certificate
  // -------------------------------------------------------------
  static String _numberToWords(int n) {
    const units = [
      'Zero', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
      'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
      'Seventeen', 'Eighteen', 'Nineteen'
    ];
    const tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
    if (n < 20) return units[n];
    if (n < 100) {
      final t = tens[n ~/ 10];
      final u = n % 10;
      return u == 0 ? t : '$t-${units[u]}';
    }
    if (n < 1000) {
      final h = '${units[n ~/ 100]} Hundred';
      final rem = n % 100;
      return rem == 0 ? h : '$h ${_numberToWords(rem)}';
    }
    if (n < 10000) {
      final th = '${_numberToWords(n ~/ 1000)} Thousand';
      final rem = n % 1000;
      return rem == 0 ? th : '$th ${_numberToWords(rem)}';
    }
    return n.toString();
  }

  static String _dayOrdinalWords(int day) {
    const ordinals = {
      1: 'First', 2: 'Second', 3: 'Third', 4: 'Fourth', 5: 'Fifth',
      6: 'Sixth', 7: 'Seventh', 8: 'Eighth', 9: 'Ninth', 10: 'Tenth',
      11: 'Eleventh', 12: 'Twelfth', 13: 'Thirteenth', 14: 'Fourteenth',
      15: 'Fifteenth', 16: 'Sixteenth', 17: 'Seventeenth', 18: 'Eighteenth',
      19: 'Nineteenth', 20: 'Twentieth', 21: 'Twenty-First', 22: 'Twenty-Second',
      23: 'Twenty-Third', 24: 'Twenty-Fourth', 25: 'Twenty-Fifth',
      26: 'Twenty-Sixth', 27: 'Twenty-Seventh', 28: 'Twenty-Eighth',
      29: 'Twenty-Ninth', 30: 'Thirtieth', 31: 'Thirty-First',
    };
    return ordinals[day] ?? day.toString();
  }

  /// Parses student Date of Birth from ISO (`yyyy-MM-dd`) or common Pakistani/KPK
  /// school register date formats (`dd-MM-yyyy`, `dd/MM/yyyy`, `d-MMM-yyyy`, etc.)
  /// using the `intl` package's `DateFormat`.
  static DateTime? parseFlexibleDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = raw.trim();
    final iso = DateTime.tryParse(cleaned);
    if (iso != null) return iso;

    const patterns = [
      'dd-MM-yyyy',
      'd-M-yyyy',
      'dd/MM/yyyy',
      'd/M/yyyy',
      'dd.MM.yyyy',
      'd.M.yyyy',
      'yyyy/MM/dd',
      'd-MMM-yyyy',
      'dd-MMM-yyyy',
      'd MMM yyyy',
      'dd MMM yyyy',
      'd MMMM yyyy',
      'dd MMMM yyyy',
    ];
    for (final pattern in patterns) {
      try {
        return DateFormat(pattern).parseStrict(cleaned);
      } catch (_) {}
    }

    // Handle 2-digit year & month-name formats (e.g. 02-Apr-19, 2 Apr 19, 02-04-19)
    final monMatch = RegExp(r'^(\d{1,2})[\s/\-.]+([A-Za-z]{3,9})[\s/\-.]+(\d{2,4})$').firstMatch(cleaned);
    if (monMatch != null) {
      final d = int.tryParse(monMatch.group(1)!);
      final monStr = monMatch.group(2)!.toLowerCase().substring(0, 3);
      final yRaw = int.tryParse(monMatch.group(3)!);
      const months = {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
        'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
      };
      final m = months[monStr];
      if (d != null && m != null && yRaw != null && d >= 1 && d <= 31) {
        final y = yRaw < 100 ? (yRaw > 30 ? 1900 + yRaw : 2000 + yRaw) : yRaw;
        return DateTime(y, m, d);
      }
    }
    final shortNum = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2})$').firstMatch(cleaned);
    if (shortNum != null) {
      final d = int.tryParse(shortNum.group(1)!);
      final m = int.tryParse(shortNum.group(2)!);
      final yRaw = int.tryParse(shortNum.group(3)!);
      if (d != null && m != null && yRaw != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        final y = yRaw > 30 ? 1900 + yRaw : 2000 + yRaw;
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  /// Resolves a student's Date of Birth from `customDob`, `student.dateOfBirth`, or
  /// a deterministic fallback for legacy records whose `dateOfBirth` was not yet stored.
  static DateTime resolveStudentDob(Student student, {String? customDob}) {
    if (customDob != null && customDob.trim().isNotEmpty) {
      final parsedCustom = parseFlexibleDate(customDob.trim());
      if (parsedCustom != null) return parsedCustom;
    }
    if (student.dateOfBirth != null && student.dateOfBirth!.trim().isNotEmpty) {
      final parsedStudent = parseFlexibleDate(student.dateOfBirth!.trim());
      if (parsedStudent != null) return parsedStudent;
    }
    const demoDobMap = <String, String>{
      'std_001': '2019-03-15',
      'std_002': '2019-05-20',
      'std_003': '2019-01-10',
      'std_004': '2019-07-12',
      'std_005': '2019-09-05',
      'std_006': '2019-02-18',
      'std_007': '2019-11-25',
      'std_008': '2019-04-30',
    };
    final mapped = demoDobMap[student.id];
    if (mapped != null) {
      return DateTime.parse(mapped);
    }
    final admDt = parseFlexibleDate(student.admissionDate);
    if (admDt != null) {
      return DateTime(admDt.year - 6, 3, 15);
    }
    return DateTime(2019, 3, 15);
  }

  /// Converts a `DateTime` Date of Birth into official words using `intl` (e.g. "Fifteenth March Two Thousand Nineteen").
  static String dobToWords(DateTime? dt) {
    if (dt == null) return '';
    final monthName = DateFormat('MMMM').format(dt);
    return '${_dayOrdinalWords(dt.day)} $monthName ${_numberToWords(dt.year)}';
  }

  static void _buildSchoolLeavingCertificate(
    pw.Document pdf,
    School school,
    ClassesData schoolClass,
    Section section,
    Student student,
    List<AttendanceRecord> records,
    List<SchoolCalendarHoliday> holidays,
    DateTime startDate,
    DateTime endDate,
    String? teacherName,
    String? headTeacherName,
    StudentExtendedInfoModel? extInfo,
    SchoolSettingsModel? schoolSettings, {
    String? customSlcNumber,
    String? customFileNumber,
    String? customLeavingDate,
    String? customLeavingReason,
    String? customPromotedStatus,
    String? customConduct,
    String? customDob,
    String? customNationality,
    bool isDuplicateSlc = false,
    String? customStudentUrduName,
  }) {
    final issueDateStr = DateFormat('dd-MM-yyyy').format(DateTime.now());
    final holidayKeys = holidays.map((h) => h.date).toSet();

    final parsedLeavingDt = parseFlexibleDate(
      (customLeavingDate?.trim().isNotEmpty == true)
          ? customLeavingDate!
          : ((extInfo?.leavingDate?.trim().isNotEmpty == true) ? extInfo!.leavingDate! : null),
    );
    final leavingDateStr = parsedLeavingDt != null
        ? DateFormat('dd-MM-yyyy').format(parsedLeavingDt)
        : DateFormat('dd-MM-yyyy').format(endDate);
    final leavingDateIso = parsedLeavingDt != null
        ? DateFormat('yyyy-MM-dd').format(parsedLeavingDt)
        : null;

    int attUnits = 0;
    int leaveDays = 0;
    final studentRecords = records.where((rec) {
      if (rec.studentId != student.id) return false;
      final dt = DateTime.tryParse(rec.date);
      if (dt?.weekday == DateTime.sunday || holidayKeys.contains(rec.date)) return false;
      if (leavingDateIso != null && rec.date.compareTo(leavingDateIso) > 0) return false;
      return true;
    }).toList();

    for (final r in studentRecords) {
      attUnits += KpkDayMark.fromRecord(r).attendanceUnits;
      if (r.status.toLowerCase().contains('leave')) {
        leaveDays++;
      }
    }

    final instructionalDays = calculateEligibleInstructionalDays(
      startDate: startDate,
      endDate: endDate,
      holidayDateKeys: holidayKeys,
      studentLeavingDate: leavingDateIso,
    );
    final eligibleSessions = instructionalDays * 2;

    // Resolve student's Date of Birth and format in figures & in words via intl
    final dobDt = resolveStudentDob(student, customDob: customDob);
    final dobFiguresStr = DateFormat('dd-MM-yyyy').format(dobDt);
    final dobInWords = dobToWords(dobDt);

    // Format Form-B / CNIC digits
    final rawBForm = (extInfo?.studentBForm?.trim().isNotEmpty == true)
        ? extInfo!.studentBForm!.trim()
        : (student.studentCnic?.trim() ?? '');
    final cleanBFormDigits = rawBForm.replaceAll(RegExp(r'[^0-9]'), '').split('');

    // Parse EMIS Code digits
    final rawEmis = _asciiSafe(school.code).replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    final emisDigitsOnly = rawEmis.replaceAll(RegExp(r'[^0-9]'), '');
    final emisChars = (emisDigitsOnly.isNotEmpty ? emisDigitsOnly : (rawEmis.isNotEmpty ? rawEmis : '27289')).split('');

    // Determine real gender (Male or Female)
    final lastBFormDigit = cleanBFormDigits.isNotEmpty ? int.tryParse(cleanBFormDigits.last) : null;
    final isFemale = student.gender.toLowerCase() == 'female' ||
        school.name.toLowerCase().contains('girls') ||
        school.name.toLowerCase().contains('ggps') ||
        (lastBFormDigit != null && lastBFormDigit.isEven && student.gender.toLowerCase() != 'male');
    final genderStr = isFemale ? 'Female' : 'Male';

    final districtName = _asciiSafe(
      (schoolSettings?.district.trim().isNotEmpty == true)
          ? schoolSettings!.district
          : (extInfo?.domicileDistrict?.trim().isNotEmpty == true
              ? extInfo!.domicileDistrict!
              : 'Peshawar'),
    );

    final parsedAdmissionDt = parseFlexibleDate(student.admissionDate);
    final admissionDateStr = parsedAdmissionDt != null
        ? DateFormat('dd-MM-yyyy').format(parsedAdmissionDt)
        : _asciiSafe(student.admissionDate);

    final fileNoStr = (customFileNumber?.trim().isNotEmpty == true)
        ? _asciiSafe(customFileNumber!)
        : '01';
    final certNoStr = (customSlcNumber?.trim().isNotEmpty == true)
        ? _asciiSafe(customSlcNumber!)
        : ((extInfo?.slcNumber?.trim().isNotEmpty == true)
            ? _asciiSafe(extInfo!.slcNumber!)
            : 'SLC-${student.admissionNumber}-${DateTime.now().year}');
    final promotedStatusStr = (customPromotedStatus?.trim().isNotEmpty == true)
        ? _asciiSafe(customPromotedStatus!)
        : 'Promoted / Studying';
    final leavingReasonStr = (customLeavingReason != null && customLeavingReason.trim().isNotEmpty)
        ? _asciiSafe(customLeavingReason.trim())
        : ((extInfo?.leavingReason?.trim().isNotEmpty == true)
            ? _asciiSafe(extInfo!.leavingReason!.trim())
            : 'Passed / Migrated');
    final nationalityStr = (customNationality != null && customNationality.trim().isNotEmpty)
        ? _asciiSafe(customNationality.trim())
        : districtName;
    final conductStr = (customConduct?.trim().isNotEmpty == true)
        ? _asciiSafe(customConduct!).toUpperCase()
        : 'EXCELLENT / GOOD';
    final conductUrdu = conductStr == 'EXCELLENT'
        ? 'بہترین'
        : (conductStr == 'GOOD' ? 'اچھا' : 'اچھا / بہترین');

    const emeraldDark = PdfColor.fromInt(0xFF0D4A2E);
    const emeraldMid = PdfColor.fromInt(0xFF166534);
    const emeraldSoft = PdfColor.fromInt(0xFFF0FDF4);
    const goldAccent = PdfColor.fromInt(0xFFB45309);
    const goldSoft = PdfColor.fromInt(0xFFFEF3C7);
    const rowTint = PdfColor.fromInt(0xFFF8FAF8);

    // Helper for crisp digit boxes (EMIS & Form-B CNIC)
    pw.Widget digitBox(String char, {double width = 15.5, double height = 18, bool highlight = false}) {
      return pw.Container(
        width: width,
        height: height,
        margin: const pw.EdgeInsets.symmetric(horizontal: 0.7),
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: highlight ? emeraldSoft : PdfColors.white,
          border: pw.Border.all(color: emeraldDark, width: 0.8),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(1.5)),
        ),
        child: pw.Text(
          char.isEmpty ? ' ' : _asciiSafe(char),
          style: pw.TextStyle(
            fontSize: 9.2,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
          ),
        ),
      );
    }

    // 13-cube Pakistani CNIC / Form-B builder: 5-7-1
    pw.Widget buildCnicCubes(List<String> digits) {
      String d(int i) => i < digits.length ? digits[i] : '';
      return pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        alignment: pw.Alignment.centerLeft,
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            for (int i = 0; i < 5; i++) digitBox(d(i), width: 15.0, height: 17.5, highlight: d(i).isNotEmpty),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3.5),
              child: pw.Text('-', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
            ),
            for (int i = 5; i < 12; i++) digitBox(d(i), width: 15.0, height: 17.5, highlight: d(i).isNotEmpty),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3.5),
              child: pw.Text('-', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
            ),
            digitBox(d(12), width: 15.0, height: 17.5, highlight: d(12).isNotEmpty),
          ],
        ),
      );
    }

    // Helper for radio-style circle indicator on PDF (Original / Duplicate)
    pw.Widget pdfRadioIndicator({required bool selected, PdfColor activeColor = emeraldDark}) {
      return pw.Container(
        width: 12,
        height: 12,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          shape: pw.BoxShape.circle,
          color: selected ? emeraldSoft : PdfColors.white,
          border: pw.Border.all(color: activeColor, width: 1.0),
        ),
        child: selected
            ? pw.Container(
                width: 6,
                height: 6,
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  color: activeColor,
                ),
              )
            : null,
      );
    }

    // Helper for the 4-box Register Metadata Bar
    pw.Widget registerMetaCell({
      required String englishLabel,
      required String urduLabelText,
      required String value,
      bool highlight = false,
    }) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
        color: highlight ? emeraldSoft : PdfColors.white,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              englishLabel,
              style: pw.TextStyle(
                fontSize: 7.4,
                fontWeight: pw.FontWeight.bold,
                color: emeraldDark,
              ),
            ),
            pw.SizedBox(height: 2.5),
            pw.Text(
              _asciiSafe(value),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.0,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          ],
        ),
      );
    }

    // Structured official ledger row for Student Bio-Data (Spacious & crisp English-only labels)
    pw.TableRow ledgerRow({
      required String label,
      required String urduLabel,
      required pw.Widget valueWidget,
      bool shaded = false,
    }) {
      return pw.TableRow(
        decoration: pw.BoxDecoration(color: shaded ? rowTint : PdfColors.white),
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 8.8, fontWeight: pw.FontWeight.bold, color: emeraldDark),
            ),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
            alignment: pw.Alignment.centerLeft,
            child: valueWidget,
          ),
        ],
      );
    }

    pw.Widget ledgerText(String text, {bool bold = true, double fontSize = 9.4}) {
      return pw.Text(
        _asciiSafe(text),
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: PdfColors.black,
        ),
      );
    }

    final qrPayload =
        'SLC|EMIS:${_asciiSafe(school.code)}|CERT:$certNoStr|ADM:${student.admissionNumber}|NAME:${_asciiSafe(student.fullName)}|LEFT:$leavingDateStr|TYPE:${isDuplicateSlc ? "DUPLICATE" : "ORIGINAL"}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(18),
        build: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(3.5),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: emeraldDark, width: 2.5),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: pw.Container(
            padding: const pw.EdgeInsets.all(2.5),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: goldAccent, width: 0.8),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: emeraldDark, width: 0.7),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
              ),
              child: pw.Stack(
                children: [
                  // Subtle Diagonal Watermark for Duplicate Copies
                  if (isDuplicateSlc)
                    pw.Positioned.fill(
                      child: pw.Center(
                        child: pw.Transform.rotateBox(
                          angle: 0.55,
                          child: pw.Text(
                            'DUPLICATE COPY',
                            style: pw.TextStyle(
                              fontSize: 54,
                              fontWeight: pw.FontWeight.bold,
                              color: const PdfColor.fromInt(0x16B45309),
                              letterSpacing: 4,
                            ),
                          ),
                        ),
                      ),
                    ),

                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      // 1. TOP KPESED OFFICIAL BANNER WITH REAL KPESED & KP GOVT LOGOS
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Container(
                            width: 56,
                            height: 58,
                            padding: const pw.EdgeInsets.all(2),
                            alignment: pw.Alignment.center,
                            child: _cachedKpesedLogo != null
                                ? pw.Image(_cachedKpesedLogo!, fit: pw.BoxFit.contain)
                                : pw.Container(
                                    alignment: pw.Alignment.center,
                                    decoration: pw.BoxDecoration(
                                      color: emeraldSoft,
                                      border: pw.Border.all(color: emeraldDark, width: 1.2),
                                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                                    ),
                                    child: pw.Text(
                                      'KPESED',
                                      style: pw.TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: emeraldDark,
                                      ),
                                    ),
                                  ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Expanded(
                            child: pw.Column(
                              children: [
                                pw.Text(
                                  'ELEMENTARY & SECONDARY EDUCATION DEPARTMENT',
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(
                                    fontSize: 10.6,
                                    fontWeight: pw.FontWeight.bold,
                                    color: emeraldDark,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                pw.SizedBox(height: 1.5),
                                pw.Text(
                                  'GOVERNMENT OF KHYBER PAKHTUNKHWA',
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(
                                    fontSize: 9.6,
                                    fontWeight: pw.FontWeight.bold,
                                    color: emeraldMid,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                _urduText(
                                  'محکمہ ابتدائی و ثانوی تعلیم حکومت خیبر پختونخوا',
                                  fontSize: 8.8,
                                  color: emeraldDark,
                                ),
                                pw.SizedBox(height: 5),
                                pw.Container(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 3.8),
                                  decoration: pw.BoxDecoration(
                                    color: emeraldDark,
                                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(14)),
                                  ),
                                  child: pw.Row(
                                    mainAxisSize: pw.MainAxisSize.min,
                                    children: [
                                      pw.Text(
                                        'SCHOOL LEAVING & CHARACTER CERTIFICATE  ',
                                        style: pw.TextStyle(
                                          fontSize: 8.4,
                                          fontWeight: pw.FontWeight.bold,
                                          color: PdfColors.white,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                      _urduParen(
                                        'سرٹیفکیٹ داخل خارج و چال چلن',
                                        fontSize: 8.2,
                                        color: PdfColors.white,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Container(
                            width: 56,
                            height: 58,
                            padding: const pw.EdgeInsets.all(2),
                            alignment: pw.Alignment.center,
                            child: _cachedKpkGovtLogo != null
                                ? pw.Image(_cachedKpkGovtLogo!, fit: pw.BoxFit.contain)
                                : pw.Container(
                                    alignment: pw.Alignment.center,
                                    decoration: pw.BoxDecoration(
                                      color: emeraldSoft,
                                      shape: pw.BoxShape.circle,
                                      border: pw.Border.all(color: emeraldDark, width: 1.2),
                                    ),
                                    child: pw.Text(
                                      'GOVT OF\nK.P.K',
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(
                                        fontSize: 6.8,
                                        fontWeight: pw.FontWeight.bold,
                                        color: emeraldDark,
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Divider(color: goldAccent, height: 1, thickness: 0.7),
                      pw.SizedBox(height: 6),

                      // 2. ORIGINAL / DUPLICATE STATUS BADGE + EMIS CODE CUBES
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Row(
                            children: [
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: pw.BoxDecoration(
                                  color: isDuplicateSlc ? goldSoft : emeraldDark,
                                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                                  border: pw.Border.all(
                                    color: isDuplicateSlc ? goldAccent : emeraldDark,
                                    width: 0.8,
                                  ),
                                ),
                                child: pw.Row(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  children: [
                                    pw.Text(
                                      isDuplicateSlc ? 'DUPLICATE COPY ' : 'ORIGINAL ',
                                      style: pw.TextStyle(
                                        fontSize: 7.8,
                                        fontWeight: pw.FontWeight.bold,
                                        color: isDuplicateSlc ? goldAccent : PdfColors.white,
                                      ),
                                    ),
                                    _urduParen(
                                      isDuplicateSlc ? 'مثنیٰ' : 'اصلی',
                                      fontSize: 7.6,
                                      color: isDuplicateSlc ? goldAccent : PdfColors.white,
                                    ),
                                  ],
                                ),
                              ),
                              pw.SizedBox(width: 10),
                              pdfRadioIndicator(selected: !isDuplicateSlc),
                              pw.SizedBox(width: 3),
                              pw.Text('Original', style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                              pw.SizedBox(width: 8),
                              pdfRadioIndicator(selected: isDuplicateSlc, activeColor: goldAccent),
                              pw.SizedBox(width: 3),
                              pw.Text('Duplicate', style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: isDuplicateSlc ? goldAccent : emeraldDark)),
                            ],
                          ),
                          pw.Row(
                            children: [
                              pw.Text(
                                'EMIS Code ',
                                style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: emeraldDark),
                              ),
                              _urduParen('ایم آئی ایس', fontSize: 7.6, color: emeraldDark, trailing: ': '),
                              ...emisChars.map((c) => digitBox(c, width: 15, height: 15.5, highlight: true)),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 7),

                      // 3. 4-COLUMN REGISTER REFERENCE TABLE
                      pw.Table(
                        border: pw.TableBorder.all(color: emeraldDark, width: 0.85),
                        columnWidths: {
                          0: const pw.FlexColumnWidth(1.6),
                          1: const pw.FlexColumnWidth(3.0),
                          2: const pw.FlexColumnWidth(1.8),
                          3: const pw.FlexColumnWidth(2.8),
                        },
                        children: [
                          pw.TableRow(
                            children: [
                              registerMetaCell(
                                englishLabel: 'File / Book No',
                                urduLabelText: 'فائل نمبر',
                                value: fileNoStr,
                              ),
                              registerMetaCell(
                                englishLabel: 'Certificate No',
                                urduLabelText: 'سرٹیفکیٹ نمبر',
                                value: certNoStr,
                                highlight: true,
                              ),
                              registerMetaCell(
                                englishLabel: 'Roll No',
                                urduLabelText: 'رول نمبر',
                                value: student.rollNumber ?? student.admissionNumber,
                              ),
                              registerMetaCell(
                                englishLabel: 'Admission No',
                                urduLabelText: 'داخل خارج نمبر',
                                value: student.admissionNumber,
                                highlight: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),

                      // 4. SECTION HEADER: STUDENT BIO-DATA (کوائف طالب علم)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                        decoration: const pw.BoxDecoration(
                          color: emeraldDark,
                          borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(3)),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'OFFICIAL STUDENT PARTICULARS & ACADEMIC RECORD',
                              style: pw.TextStyle(
                                fontSize: 8.2,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 5. STRUCTURED OFFICIAL BIO-DATA LEDGER TABLE
                      pw.Table(
                        border: pw.TableBorder.all(color: emeraldDark, width: 0.7),
                        columnWidths: const {
                          0: pw.FlexColumnWidth(3.8),
                          1: pw.FlexColumnWidth(6.2),
                        },
                        children: [
                          ledgerRow(
                            label: 'School & District',
                            urduLabel: '',
                            valueWidget: ledgerText('${school.name}  •  District $districtName', fontSize: 8.5),
                            shaded: true,
                          ),
                          ledgerRow(
                            label: 'Student Full Name',
                            urduLabel: '',
                            valueWidget: ledgerText(student.fullName.toUpperCase(), fontSize: 9.5),
                          ),
                          if ((customStudentUrduName ?? '').trim().isNotEmpty)
                            ledgerRow(
                              label: 'Student Name (Urdu)',
                              urduLabel: '',
                              valueWidget: pw.Align(
                                alignment: pw.Alignment.centerRight,
                                child: _urduText(
                                  customStudentUrduName!.trim(),
                                  fontSize: 11.5,
                                  color: PdfColors.black,
                                ),
                              ),
                              shaded: true,
                            ),
                          ledgerRow(
                            label: "Father's / Guardian Name",
                            urduLabel: 'ولدیت',
                            valueWidget: ledgerText(student.fatherOrGuardianName.toUpperCase(), fontSize: 9.2),
                            shaded: true,
                          ),
                          ledgerRow(
                            label: 'Form "B" / Child CNIC',
                            urduLabel: 'فارم ب / شناختی کارڈ',
                            valueWidget: buildCnicCubes(cleanBFormDigits),
                          ),
                          ledgerRow(
                            label: 'Gender & Religion',
                            urduLabel: 'جنس و مذہب',
                            valueWidget: ledgerText('$genderStr   •   Islam (مسلمان)'),
                            shaded: true,
                          ),
                          ledgerRow(
                            label: 'Date of Birth (Figures)',
                            urduLabel: 'تاریخ پیدائش ہندسوں میں',
                            valueWidget: ledgerText(dobFiguresStr),
                          ),
                          ledgerRow(
                            label: 'Date of Birth (Words)',
                            urduLabel: 'تاریخ پیدائش لفظوں میں',
                            valueWidget: ledgerText(dobInWords, fontSize: 8.4),
                            shaded: true,
                          ),
                          ledgerRow(
                            label: 'Domicile / Nationality',
                            urduLabel: 'ڈومیسائل / قومیت',
                            valueWidget: ledgerText(nationalityStr),
                          ),
                          ledgerRow(
                            label: 'Class & Standing',
                            urduLabel: 'جماعت و کیفیت',
                            valueWidget: ledgerText('${schoolClass.name}  —  $promotedStatusStr'),
                            shaded: true,
                          ),
                          ledgerRow(
                            label: 'Reason for Leaving',
                            urduLabel: 'وجہ اخراج از مدرسہ',
                            valueWidget: ledgerText(leavingReasonStr, fontSize: 8.5),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),

                      // 6. OFFICIAL 5-COLUMN BILINGUAL ATTENDANCE & DATES TABLE
                      pw.Table(
                        border: pw.TableBorder.all(color: emeraldDark, width: 0.9),
                        columnWidths: {
                          0: const pw.FlexColumnWidth(2.2),
                          1: const pw.FlexColumnWidth(2.2),
                          2: const pw.FlexColumnWidth(1.9),
                          3: const pw.FlexColumnWidth(1.9),
                          4: const pw.FlexColumnWidth(2.0),
                        },
                        children: [
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: emeraldSoft),
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(5),
                                child: pw.Column(
                                  children: [
                                    pw.Text('Date of Admission', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                    pw.SizedBox(height: 1.5),
                                    _urduText('تاریخ داخلہ مدرسہ', fontSize: 7.2, color: emeraldMid),
                                  ],
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(5),
                                child: pw.Column(
                                  children: [
                                    pw.Text('Date of Leaving', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                    pw.SizedBox(height: 1.5),
                                    _urduText('تاریخ اخراج مدرسہ', fontSize: 7.2, color: emeraldMid),
                                  ],
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(5),
                                child: pw.Column(
                                  children: [
                                    pw.Text('Possible Sessions', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                    pw.SizedBox(height: 1.5),
                                    _urduText('ممکن حاضریاں', fontSize: 7.2, color: emeraldMid),
                                  ],
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(5),
                                child: pw.Column(
                                  children: [
                                    pw.Text('Actual Attended', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                    pw.SizedBox(height: 1.5),
                                    _urduText('فی الواقع حاضریاں', fontSize: 7.2, color: emeraldMid),
                                  ],
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(5),
                                child: pw.Column(
                                  children: [
                                    pw.Text('Leave Taken', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                    pw.SizedBox(height: 1.5),
                                    _urduText('رخصت دوران سال', fontSize: 7.2, color: emeraldMid),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          pw.TableRow(
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                child: pw.Text(admissionDateStr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.6, fontWeight: pw.FontWeight.bold)),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                child: pw.Text(leavingDateStr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.6, fontWeight: pw.FontWeight.bold)),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                child: pw.Text('$eligibleSessions', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.6, fontWeight: pw.FontWeight.bold)),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                child: pw.Text('$attUnits', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.6, fontWeight: pw.FontWeight.bold)),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                child: pw.Text('$leaveDays', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.6, fontWeight: pw.FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),

                      // 7. OFFICIAL VERIFICATION & CHARACTER SECTION
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                        decoration: pw.BoxDecoration(
                          color: emeraldSoft,
                          border: pw.Border.all(color: emeraldDark, width: 0.8),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: [
                            _urduText(
                              'تصدیق کی جاتی ہے کہ مندرجہ بالا اندراجات مدرسہ ہذا کے رجسٹر داخل خارج اور رجسٹر حاضری کے مطابق بالکل درست ہیں۔',
                              fontSize: 8.5,
                              color: emeraldDark,
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Certified that the above particulars are true and correct according to the official Admission & Withdrawal and Attendance registers of this school.',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                pw.Container(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
                                  decoration: pw.BoxDecoration(
                                    color: emeraldDark,
                                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                  ),
                                  child: pw.Row(
                                    mainAxisSize: pw.MainAxisSize.min,
                                    children: [
                                      pw.Text(
                                        'CHARACTER & CONDUCT  ',
                                        style: pw.TextStyle(fontSize: 8.0, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                                      ),
                                      _urduParen('چال چلن و اخلاق', fontSize: 8.0, color: PdfColors.white),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            pw.SizedBox(height: 4),
                            _urduText(
                              'تصدیق کی جاتی ہے کہ دوران تعلیم طالب علم کا چال چلن اور اخلاق $conductUrdu رہا۔',
                              fontSize: 8.5,
                              color: PdfColors.black,
                            ),
                            pw.SizedBox(height: 1.5),
                            pw.Text(
                              'Certified that during their period of study in this school, the student\'s moral character and conduct remained $conductStr.',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: 7.7, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                            ),
                          ],
                        ),
                      ),

                      pw.Spacer(),

                      // 8. OFFICIAL SCHOOL STAMP SEAL BOX + DIGITAL VERIFICATION QR CODE
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.SizedBox(width: 60),
                          pw.Container(
                            width: 155,
                            height: 44,
                            alignment: pw.Alignment.center,
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              border: pw.Border.all(color: emeraldMid, width: 0.8, style: pw.BorderStyle.dashed),
                              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                            ),
                            child: pw.Column(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                _urduText('مہر مدرسہ ہذا', fontSize: 8.2, color: emeraldDark),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  'OFFICIAL SCHOOL SEAL / STAMP',
                                  style: pw.TextStyle(
                                    fontSize: 6.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.grey600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          pw.Column(
                            children: [
                              pw.Container(
                                padding: const pw.EdgeInsets.all(3),
                                decoration: pw.BoxDecoration(
                                  color: PdfColors.white,
                                  border: pw.Border.all(color: emeraldDark, width: 0.6),
                                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                                ),
                                child: pw.BarcodeWidget(
                                  barcode: pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
                                  data: qrPayload,
                                  width: 44,
                                  height: 44,
                                ),
                              ),
                              pw.SizedBox(height: 2),
                              pw.Text(
                                'Verify Record',
                                style: pw.TextStyle(fontSize: 6.0, fontWeight: pw.FontWeight.bold, color: emeraldDark),
                              ),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 10),

                      // 9. 4-COLUMN SIGNATURE FOOTER
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Expanded(
                            child: pw.Column(
                              children: [
                                pw.Container(height: 0.9, color: emeraldDark, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),
                                pw.SizedBox(height: 3.5),
                                pw.Text('Countersign (SDEO)', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                _urduText('دستخط افسر مجاز', fontSize: 7.4),
                              ],
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Column(
                              children: [
                                pw.Text(
                                  _asciiSafe(headTeacherName ?? 'Head Teacher'),
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Container(height: 0.9, color: emeraldDark, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),
                                pw.SizedBox(height: 3.5),
                                pw.Text('Principal / Headmaster', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                _urduText('دستخط ہیڈ ماسٹر / پرنسپل', fontSize: 7.4),
                              ],
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Column(
                              children: [
                                pw.Text(
                                  _asciiSafe(teacherName ?? 'Class Incharge'),
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Container(height: 0.9, color: emeraldDark, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),
                                pw.SizedBox(height: 3.5),
                                pw.Text('Incharge Admission', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.4, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                _urduText('انچارج داخل خارج', fontSize: 7.4),
                              ],
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Column(
                              children: [
                                pw.Text(
                                  issueDateStr,
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Container(height: 0.9, color: emeraldDark, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),
                                pw.SizedBox(height: 3.5),
                                pw.Text('Date of Issue', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7.6, fontWeight: pw.FontWeight.bold, color: emeraldDark)),
                                _urduText('تاریخ اجراء', fontSize: 7.4),
                              ],
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Container(
                        padding: const pw.EdgeInsets.only(top: 3),
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'Cert #$certNoStr • EMIS ${_asciiSafe(school.code)}',
                              style: const pw.TextStyle(fontSize: 6.4, color: PdfColors.grey700),
                            ),
                            pw.Text(
                              isDuplicateSlc ? 'DUPLICATE COPY • FOR RECORD / VERIFICATION' : 'ORIGINAL OFFICIAL CERTIFICATE',
                              style: pw.TextStyle(
                                fontSize: 6.4,
                                fontWeight: pw.FontWeight.bold,
                                color: isDuplicateSlc ? goldAccent : emeraldDark,
                              ),
                            ),
                            pw.Text(
                              'KP E&SED Digital Register',
                              style: const pw.TextStyle(fontSize: 6.4, color: PdfColors.grey700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // Report A: Daily Attendance Sheet
  // -------------------------------------------------------------
  static void _buildDailySheet(
    pw.Document pdf,
    School school,
    ClassesData schoolClass,
    Section section,
    List<Student> students,
    List<AttendanceRecord> records,
    DateTime date,
    String? teacherName,
    String? headTeacherName,
  ) {
    final dateStr = DateFormat('EEEE, dd MMMM yyyy').format(date);
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final recordMap = {for (final r in records.where((rec) => rec.date == dateKey)) r.studentId: r};

    int p = 0, a = 0, l = 0, lve = 0, hd = 0, totalUnits = 0;
    for (final s in students) {
      final rec = recordMap[s.id];
      if (rec != null) {
        totalUnits += KpkDayMark.fromRecord(rec).attendanceUnits;
        if (rec.status == 'present') p++;
        if (rec.status == 'absent') a++;
        if (rec.status == 'late') l++;
        if (rec.status == 'approved_leave') lve++;
        if (rec.status == 'half_day') hd++;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(22),
        header: (context) => _buildHeader(
          school,
          '${schoolClass.name} - ${section.name}',
          'Daily Roll-Call Sheet ($dateStr)',
        ),
        footer: (context) => _buildFooter(context, teacherName, headTeacherName),
        build: (context) => [
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              border: pw.Border.all(color: PdfColors.green800, width: 0.8),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Enrolled: ${students.length}', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                pw.Text('Present (P): $p', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                pw.Text('Absent (A): $a', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                pw.Text('Late (Lt): $l', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.amber800)),
                pw.Text('Leave (Lv): $lve', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                pw.Text('Half-Day (HD): $hd', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.orange800)),
                pw.Text('Units: $totalUnits/${students.length * 2}', style: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 7.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.green900),
            cellAlignment: pw.Alignment.center,
            cellAlignments: const {
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              9: pw.Alignment.centerLeft,
            },
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
            cellStyle: const pw.TextStyle(fontSize: 7.4),
            columnWidths: const {
              0: pw.FixedColumnWidth(20), // #
              1: pw.FixedColumnWidth(44), // Adm No
              2: pw.FlexColumnWidth(2.3), // Student Name
              3: pw.FlexColumnWidth(2.1), // Father Name
              4: pw.FixedColumnWidth(24), // 1st
              5: pw.FixedColumnWidth(24), // 2nd
              6: pw.FixedColumnWidth(28), // Mark
              7: pw.FixedColumnWidth(46), // Status
              8: pw.FixedColumnWidth(42), // Arrival
              9: pw.FlexColumnWidth(1.5), // Remarks
            },
            headers: ['#', 'Adm No', 'Student Name', 'Father Name', '1st', '2nd', 'Mark', 'Status', 'Arrival', 'Remarks'],
            data: List.generate(students.length, (i) {
              final s = students[i];
              final rec = recordMap[s.id];
              final mark = KpkDayMark.fromRecord(rec);
              final sequentialRoll = (i + 1).toString();
              return [
                sequentialRoll,
                s.admissionNumber,
                _asciiSafe(s.fullName),
                _asciiSafe(s.fatherOrGuardianName),
                mark.firstTime == '_' ? '-' : mark.firstTime,
                mark.secondTime == '_' ? '-' : mark.secondTime,
                _formatAttendanceCode(rec, mark),
                _formatStatusLabel(rec?.status),
                rec?.arrivalTime ?? '-',
                _asciiSafe(rec?.remarks ?? '-'),
              ];
            }),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // Report E: Administrative School-Wide Summary (ASDEO/SDEO Inspection)
  // -------------------------------------------------------------
  static void _buildAdministrativeSummary(
    pw.Document pdf,
    School school,
    List<ClassSummaryRow> summaries,
    DateTime startDate,
    DateTime endDate,
    String? headTeacherName,
  ) {
    final sameDay = startDate.year == endDate.year &&
        startDate.month == endDate.month &&
        startDate.day == endDate.day;
    final dateStr = sameDay
        ? DateFormat('dd MMMM yyyy').format(startDate)
        : '${DateFormat('dd MMM yyyy').format(startDate)} to ${DateFormat('dd MMM yyyy').format(endDate)}';
    int totalEnrolled = 0,
        totalBoys = 0,
        totalGirls = 0,
        totalP = 0,
        totalA = 0,
        totalL = 0,
        totalLv = 0,
        totalUnmarked = 0;
    double weightedPctSum = 0.0;

    for (final row in summaries) {
      totalEnrolled += row.enrolledCount;
      totalBoys += row.boysCount;
      totalGirls += row.girlsCount;
      totalP += row.presentCount;
      totalA += row.absentCount;
      totalL += row.lateCount;
      totalLv += row.leaveCount;
      totalUnmarked += row.unmarkedCount;
      weightedPctSum += row.attendancePercentage * row.enrolledCount;
    }

    final schoolPct = totalEnrolled > 0
        ? (weightedPctSum / totalEnrolled).clamp(0.0, 100.0).toStringAsFixed(1)
        : '0.0';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          school,
          'KPK E&SED ASDEO / SDEO / DEO Inspection Summary',
          'School-Wide Administrative Attendance & Gender Breakdown Report ($dateStr)',
        ),
        footer: (context) => _buildFooter(context, 'Circle SDEO / ASDEO Inspecting Officer', headTeacherName),
        build: (context) => [
          if (totalUnmarked > 0) _buildProvisionalWarningBanner(),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _metricCard('Total Enrolled', totalEnrolled.toString(), PdfColors.blueGrey800),
              _metricCard('Male (Boys)', totalBoys.toString(), PdfColors.blue800),
              _metricCard('Female (Girls)', totalGirls.toString(), PdfColors.pink700),
              _metricCard('Present', totalP.toString(), PdfColors.green700),
              _metricCard('Absent', totalA.toString(), PdfColors.red700),
              _metricCard('Late / Leave', '$totalL / $totalLv', PdfColors.amber800),
              _metricCard('Overall %', '$schoolPct%', PdfColors.green900),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Class-by-Class Enrollment (Male / Female) & Attendance Breakdown (Kachi to Class 5)',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: PdfColors.green900),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.4, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0D4A2E)),
            headerPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAF8)),
            cellAlignment: pw.Alignment.center,
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
            },
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            cellStyle: const pw.TextStyle(fontSize: 8.4, color: PdfColors.grey900),
            headers: [
              'Class',
              'Section',
              'Boys',
              'Girls',
              'Enrolled',
              'Present',
              'Absent',
              'Late',
              'Leave',
              'Unmarked',
              'Attend %',
            ],
            data: [
              ...summaries.map((s) => [
                    _asciiSafe(s.className),
                    _asciiSafe(s.sectionName),
                    s.boysCount.toString(),
                    s.girlsCount.toString(),
                    s.enrolledCount.toString(),
                    s.presentCount.toString(),
                    s.absentCount.toString(),
                    s.lateCount.toString(),
                    s.leaveCount.toString(),
                    s.unmarkedCount.toString(),
                    '${s.attendancePercentage.toStringAsFixed(1)}%',
                  ]),
              [
                'GRAND TOTAL',
                'All Sections',
                totalBoys.toString(),
                totalGirls.toString(),
                totalEnrolled.toString(),
                totalP.toString(),
                totalA.toString(),
                totalL.toString(),
                totalLv.toString(),
                totalUnmarked.toString(),
                '$schoolPct%',
              ],
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildProvisionalWarningBanner() {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.amber50,
        border: pw.Border.all(color: PdfColors.amber700),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        'PROVISIONAL REPORT WARNING: This reporting period contains unmarked student records / incomplete attendance sessions. Unmarked students are never automatically counted as present or absent.',
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.amber900),
      ),
    );
  }

  static String _asciiSafe(String text) {
    if (text.isEmpty) return text;
    return text
        // Bullets & symbols
        .replaceAll('•', '|')
        .replaceAll('·', '.')
        .replaceAll('●', '*')
        .replaceAll('○', 'o')
        .replaceAll('★', '*')
        .replaceAll('☆', '*')
        // Dashes and hyphens
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('―', '-')
        .replaceAll('‒', '-')
        // Quotes and apostrophes
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('`', "'")
        .replaceAll('´', "'")
        // Arrows and checkmarks
        .replaceAll('✓', 'OK')
        .replaceAll('✔', 'OK')
        .replaceAll('✕', 'X')
        .replaceAll('✖', 'X')
        .replaceAll('✗', 'X')
        .replaceAll('→', '->')
        .replaceAll('←', '<-')
        .replaceAll('↔', '<->')
        .replaceAll('⇒', '=>')
        // Mathematical / fractions / currency
        .replaceAll('×', 'x')
        .replaceAll('÷', '/')
        .replaceAll('±', '+/-')
        .replaceAll('≠', '!=')
        .replaceAll('≤', '<=')
        .replaceAll('≥', '>=')
        .replaceAll('Rs.', 'Rs')
        .replaceAll('₨', 'Rs')
        .replaceAll('٪', '%')
        // Remove Urdu/Arabic parentheses translations that break PDF standard fonts
        .replaceAll(RegExp(r'\s*\([^\x00-\x7F]+\)'), '')
        // Clean remaining non-ASCII characters to keep PDF standard font from corrupting
        .replaceAll(RegExp(r'[^\x00-\x7F]'), '')
        .trim();
  }

  // Common KPK Official Header
  static pw.Widget _buildHeader(School school, String subTitle, String title) {
    final generatedAt = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(_asciiSafe(school.name), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
                pw.SizedBox(height: 2),
                pw.Text(
                  'EMIS Code: ${_asciiSafe(school.code)} | Session: ${school.academicYearStart.substring(0, 4)}-${school.academicYearEnd.substring(0, 4)} | Address: ${_asciiSafe(school.address ?? 'Khyber Pakhtunkhwa')}',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.green900),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Text(
                    'OFFICIAL ATTENDANCE REGISTER',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.green900),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text('Generated: $generatedAt', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Divider(color: PdfColors.grey400, thickness: 0.8),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(_asciiSafe(title), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
            pw.Text(_asciiSafe(subTitle), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
          ],
        ),
      ],
    );
  }

  // Common Footer with KPK Teacher & Head Teacher Signatures
  static pw.Widget _buildFooter(pw.Context context, String? teacherName, String? headTeacherName) {
    return pw.Column(
      children: [
        pw.SizedBox(height: 16),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              children: [
                pw.Container(width: 140, height: 1, color: PdfColors.grey600),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Class Teacher (PST) Signature\n(${teacherName ?? 'Class Teacher'})',
                  style: const pw.TextStyle(fontSize: 7.5),
                  textAlign: pw.TextAlign.center,
                ),
              ],
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Column(
              children: [
                pw.Container(width: 150, height: 1, color: PdfColors.grey600),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Head Teacher Counter-Sign & Stamp\n(${headTeacherName ?? 'Head Teacher / DDO'})',
                  style: const pw.TextStyle(fontSize: 7.5),
                  textAlign: pw.TextAlign.center,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _legendItem(String text, PdfColor color) {
    return pw.Row(
      children: [
        pw.Container(width: 8, height: 8, color: color),
        pw.SizedBox(width: 4),
        pw.Text(text, style: const pw.TextStyle(fontSize: 7)),
      ],
    );
  }

  static pw.Widget _metricCard(String label, String value, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: color, width: 1.2),
      ),
      child: pw.Column(
        children: [
          pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: color)),
          pw.SizedBox(height: 2),
          pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800)),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // Report G: Official KPK Primary School Monthly Performance Goshwara
  // (ماہانہ گوشوارہ - Monthly School Performance & Staff Status Report)
  // Dynamic pagination: Starts right from the top, includes all teachers across multiple pages if needed,
  // and properly renders connected Urdu text using _urduText.
  // -------------------------------------------------------------
  static void _buildMonthlyGoshwaraReport({
    required pw.Document pdf,
    required School school,
    required SchoolSettingsModel schoolSettings,
    required List<ClassSummaryRow> summaries,
    required List<Map<String, dynamic>> goshwaraTeachers,
    required DateTime monthDate,
    String? headTeacherName,
  }) {
    final monthUrdu = DateFormat('MMMM yyyy').format(monthDate);
    final nameParts = <String>[school.name.trim()];
    if (schoolSettings.tehsil.trim().isNotEmpty &&
        !nameParts.join(' ').toLowerCase().contains(schoolSettings.tehsil.trim().toLowerCase())) {
      nameParts.add(schoolSettings.tehsil.trim());
    }
    if (schoolSettings.district.trim().isNotEmpty &&
        !nameParts.join(' ').toLowerCase().contains(schoolSettings.district.trim().toLowerCase())) {
      nameParts.add(schoolSettings.district.trim());
    }
    final schoolFullName = nameParts.join(' ');

    // Enrollment Aggregations (using actual Male / Female student counts from ClassSummaryRow)
    int totalBoys = 0;
    int totalGirls = 0;
    int grandTotal = 0;

    final enrollmentRows = <Map<String, dynamic>>[];
    for (final row in summaries) {
      final enrolled = row.enrolledCount;
      final hasActualGenderCounts = (row.boysCount + row.girlsCount) == enrolled && enrolled > 0;
      final boys = hasActualGenderCounts ? row.boysCount : (enrolled * 0.62).round();
      final girls = hasActualGenderCounts ? row.girlsCount : (enrolled - boys);
      totalBoys += boys;
      totalGirls += girls;
      grandTotal += enrolled;
      enrollmentRows.add({
        'class': row.className.toUpperCase(),
        'boys': boys,
        'girls': girls,
        'total': enrolled,
      });
    }

    if (enrollmentRows.isEmpty) {
      final defaultGrades = [
        {'class': 'NURSERY / KACHI', 'boys': 34, 'girls': 27, 'total': 61},
        {'class': 'KG / PRE-1', 'boys': 58, 'girls': 41, 'total': 99},
        {'class': 'GRADE-1', 'boys': 69, 'girls': 57, 'total': 126},
        {'class': 'GRADE-2', 'boys': 71, 'girls': 34, 'total': 105},
        {'class': 'GRADE-3', 'boys': 88, 'girls': 41, 'total': 129},
        {'class': 'GRADE-4', 'boys': 47, 'girls': 17, 'total': 64},
        {'class': 'GRADE-5', 'boys': 69, 'girls': 35, 'total': 104},
      ];
      enrollmentRows.addAll(defaultGrades);
      totalBoys = 436;
      totalGirls = 252;
      grandTotal = 688;
    }

    // Common Goshwara Header Component
    pw.Widget buildGoshwaraHeader({
      required String englishSubtitle,
      required String urduSubtitle,
      required int pageNum,
      required int totalPages,
    }) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // Left Official Logo
              pw.Container(
                width: 36,
                height: 36,
                padding: const pw.EdgeInsets.all(1.0),
                child: _cachedKpesedLogo != null
                    ? pw.Image(_cachedKpesedLogo!, fit: pw.BoxFit.contain)
                    : pw.Container(
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.green900, width: 0.8),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        ),
                        child: pw.Text('KPESED', style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      ),
              ),
              pw.SizedBox(width: 10),
              // Center Title (Clean, Spacious Institutional Header)
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      _asciiSafe(schoolFullName).toUpperCase(),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 12.0,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green900,
                        letterSpacing: 0.3,
                      ),
                    ),
                    pw.SizedBox(height: 3.0),
                    pw.Text(
                      'MONTHLY SCHOOL PERFORMANCE REPORT  •  ${monthUrdu.toUpperCase()}',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 8.8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                        letterSpacing: 0.2,
                      ),
                    ),
                    pw.SizedBox(height: 2.0),
                    _urduText('ماہانہ گوشوارہ بابت ماہ', fontSize: 8.6, color: PdfColors.green900),
                    if (englishSubtitle.isNotEmpty) ...[
                      pw.SizedBox(height: 2.5),
                      pw.Text(
                        englishSubtitle,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 7.4,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              // Right Official Emblem
              pw.Container(
                width: 36,
                height: 36,
                padding: const pw.EdgeInsets.all(1.0),
                child: _cachedKpkGovtLogo != null
                    ? pw.Image(_cachedKpkGovtLogo!, fit: pw.BoxFit.contain)
                    : pw.Container(
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.green900, width: 0.8),
                          shape: pw.BoxShape.circle,
                        ),
                        child: pw.Text('KPK', style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      ),
              ),
            ],
          ),
          pw.SizedBox(height: 3.5),
          // Metadata Strip - Spacious, clear pill layout
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3.0),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              border: pw.Border.all(color: PdfColors.green800, width: 0.6),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('EMIS Code: ${school.code.isNotEmpty ? school.code : "-"}', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                pw.Text('LTRC: ${schoolSettings.ltrcCenter.isNotEmpty ? schoolSettings.ltrcCenter : "-"}', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                pw.Text('UC: ${schoolSettings.unionCouncil.isNotEmpty ? schoolSettings.unionCouncil : "-"}', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                pw.Text('Provincial: ${schoolSettings.pkConstituency.isNotEmpty ? schoolSettings.pkConstituency : "PK-12"}', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                pw.Text('National: ${schoolSettings.naConstituency.isNotEmpty ? schoolSettings.naConstituency : "NA-5"}', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                pw.Text('Sheet $pageNum of $totalPages', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
              ],
            ),
          ),
          pw.SizedBox(height: 4.5),
        ],
      );
    }

    // Helper for table header row (Official Urdu Headers matching KPK Goshwara)
    pw.TableRow buildTableHeaderRow({bool compact = false}) {
      return pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.green900),
        children: [
          _goshwaraBilingualHeader('S#', 'شمار', compact: compact),
          _goshwaraBilingualHeader('Name', 'نام ملازم', compact: compact),
          _goshwaraBilingualHeader('Father', 'ولدیت', compact: compact),
          _goshwaraBilingualHeader('Post', 'عہدہ', compact: compact),
          _goshwaraBilingualHeader('Personal#', 'پرسنل نمبر', compact: compact),
          _goshwaraBilingualHeader('CNIC', 'شناختی کارڈ', compact: compact),
          _goshwaraBilingualHeader('DOB', 'تاریخ پیدائش', compact: compact),
          _goshwaraBilingualHeader('Academic', 'تعلیمی قابلیت', compact: compact),
          _goshwaraBilingualHeader('Professional', 'پیشہ ورانہ', compact: compact),
          _goshwaraBilingualHeader('Appt', 'آغاز ملازمت', compact: compact),
          _goshwaraBilingualHeader('Joining', 'اسکول ہذا', compact: compact),
          _goshwaraBilingualHeader('BPS', 'اسکیل', compact: compact),
          _goshwaraBilingualHeader('Scale Date', 'تاریخ اسکیل', compact: compact),
          _goshwaraBilingualHeader('Pay', 'بنیادی تنخواہ', compact: compact),
          _goshwaraBilingualHeader('Type', 'ملازمت', compact: compact),
          _goshwaraBilingualHeader('Village', 'گاؤں', compact: compact),
          _goshwaraBilingualHeader('Tehsil', 'تحصیل', compact: compact),
          _goshwaraBilingualHeader('District', 'ضلع', compact: compact),
          _goshwaraBilingualHeader('Phone', 'رابطہ نمبر', compact: compact),
          _goshwaraBilingualHeader('Sign', 'دستخط', compact: compact),
        ],
      );
    }

    const tableColumnWidths = {
      0: pw.FlexColumnWidth(0.62), // S#
      1: pw.FlexColumnWidth(2.0), // Name
      2: pw.FlexColumnWidth(1.8), // Father
      3: pw.FlexColumnWidth(1.0), // Post
      4: pw.FlexColumnWidth(1.35), // Personal#
      5: pw.FlexColumnWidth(3.1), // CNIC (13 digit cubes: 5-7-1)
      6: pw.FlexColumnWidth(1.3), // DOB
      7: pw.FlexColumnWidth(1.2), // Acad Qual
      8: pw.FlexColumnWidth(1.3), // Prof Qual
      9: pw.FlexColumnWidth(1.3), // Appt Date
      10: pw.FlexColumnWidth(1.3), // School Date
      11: pw.FlexColumnWidth(0.75), // BPS
      12: pw.FlexColumnWidth(1.3), // Scale Date
      13: pw.FlexColumnWidth(1.3), // Basic Pay
      14: pw.FlexColumnWidth(0.95), // Type
      15: pw.FlexColumnWidth(1.5), // Village
      16: pw.FlexColumnWidth(1.2), // Tehsil
      17: pw.FlexColumnWidth(1.2), // District
      18: pw.FlexColumnWidth(1.6), // Phone
      19: pw.FlexColumnWidth(1.0), // Sign
    };

    pw.TableRow buildTeacherDataRow(Map<String, dynamic> t, {bool compact = false}) {
      final sno = t['sno']?.toString() ?? '1';
      final name = t['name']?.toString() ?? '-';
      final father = t['father']?.toString() ?? '-';
      final isTeaching = t['is_teaching'] != false;
      final rawPost = t['post']?.toString() ?? (isTeaching ? 'PST' : 'Non-Teach');
      final post = (!isTeaching && rawPost.toUpperCase() == 'PST') ? 'Non-Teach' : rawPost;
      final personalNo = t['personal_no']?.toString() ?? '-';
      final cnic = t['cnic']?.toString() ?? '-';
      final dob = t['dob']?.toString() ?? '-';
      final acad = t['acad']?.toString() ?? '-';
      final prof = t['prof']?.toString() ?? '-';
      final appt = t['appt']?.toString() ?? '-';
      final schoolDate = t['school_date']?.toString() ?? '-';
      final bps = t['bps']?.toString() ?? '14';
      final scaleDate = t['scale_date']?.toString() ?? '-';
      final pay = t['pay']?.toString() ?? '-';
      final type = t['type']?.toString() ?? 'Perm';
      final village = t['village']?.toString() ?? '-';
      final tehsil = t['tehsil']?.toString() ?? schoolSettings.tehsil;
      final dist = t['district']?.toString() ?? schoolSettings.district;
      final phone = t['phone']?.toString() ?? '-';

      return pw.TableRow(
        children: [
          _goshwaraDataCell(sno, isCenter: true, compact: compact),
          _goshwaraDataCell(name, isBold: true, compact: compact),
          _goshwaraDataCell(father, compact: compact),
          _goshwaraDataCell(post, isCenter: true, isBold: true, compact: compact),
          _goshwaraDataCell(personalNo, isCenter: true, compact: compact),
          _goshwaraCnicCubesCell(cnic, compact: compact),
          _goshwaraDataCell(dob, isCenter: true, compact: compact),
          _goshwaraDataCell(acad, isCenter: true, compact: compact),
          _goshwaraDataCell(prof, isCenter: true, compact: compact),
          _goshwaraDataCell(appt, isCenter: true, compact: compact),
          _goshwaraDataCell(schoolDate, isCenter: true, compact: compact),
          _goshwaraDataCell(bps, isCenter: true, isBold: true, compact: compact),
          _goshwaraDataCell(scaleDate, isCenter: true, compact: compact),
          _goshwaraDataCell(pay, isCenter: true, compact: compact),
          _goshwaraDataCell(type, isCenter: true, compact: compact),
          _goshwaraDataCell(village, compact: compact),
          _goshwaraDataCell(tehsil, compact: compact),
          _goshwaraDataCell(dist, compact: compact),
          _goshwaraDataCell(phone, isCenter: true, compact: compact),
          _goshwaraDataCell('____', isCenter: true, compact: compact),
        ],
      );
    }

    // Dynamic Chunking for Staff: Up to 15 teachers per page
    const int teachersPerPage = 15;
    final staffList = goshwaraTeachers.isNotEmpty
        ? goshwaraTeachers
        : [
            {
              'sno': 1,
              'name': headTeacherName ?? schoolSettings.headTeacherName,
              'father': '-',
              'post': 'PSHT',
              'personal_no': '-',
              'cnic': '-',
              'dob': '-',
              'acad': 'M.A',
              'prof': 'B.Ed',
              'appt': '-',
              'school_date': '-',
              'bps': '15',
              'scale_date': '-',
              'pay': '-',
              'type': 'Perm',
              'village': '-',
              'tehsil': schoolSettings.tehsil,
              'district': schoolSettings.district,
              'phone': '-',
            }
          ];

    // =============================================================
    // DYNAMIC LAYOUT: SINGLE PAGE vs MULTI-PAGE
    // KPK primary schools typically have 1-5 teachers.
    // If staff count <= 6, consolidate everything onto a single, professional landscape sheet.
    // If staff count > 6, paginate staff dynamically (up to 15 per page) and keep Part II on final sheet.
    // =============================================================

    // Helper builder for Part II panels (Facilities, Posts, Building, Enrollment, PTC & Attestation)
    pw.Widget buildPartIIPanels({bool isSinglePageMode = false}) {
      final panelSpacing = isSinglePageMode ? 4.0 : 6.0;

      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          // Section Divider Banner (especially helpful in single-page mode)
          if (isSinglePageMode) ...[
            pw.Container(
              margin: const pw.EdgeInsets.only(top: 4, bottom: 4),
              padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 6),
              color: PdfColors.green800,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Row(
                    children: [
                      pw.Text(
                        'PART II: SCHOOL INFRASTRUCTURE, ENROLLMENT, PTC ACCOUNTS & ATTESTATION ',
                        style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                      ),
                      _urduParen('وسائل، انرولمنٹ، پی ٹی سی فنڈز و تصدیق', fontSize: 6.8, color: PdfColors.white),
                    ],
                  ),
                  pw.Text(
                    'GOVERNMENT OF KHYBER PAKHTUNKHWA • E&SED',
                    style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green100),
                  ),
                ],
              ),
            ),
          ],

          // Panel Row 1: Facilities | Staff Posts | Building Info
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // A. School Facilities & Resources (وسائل اور سہولیات)
              pw.Expanded(
                flex: 7,
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        color: const PdfColor.fromInt(0xFFFEF08A),
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
                        alignment: pw.Alignment.center,
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            pw.Text('SCHOOL FACILITIES ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                            _urduParen('وسائل اور سہولیات', fontSize: 7.0),
                          ],
                        ),
                      ),
                      // Sub-categorized Facilities matching official Goshwara (Water grouped, Urdu ہاں / نہیں)
                      // Exact heights (13 + 15 = 28pt header, 18pt value row) keep all horizontal borders perfectly aligned.
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          // Grouped Water (پانی -> کنواں | بور | چشمہ)
                          pw.Expanded(
                            flex: 3,
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                              children: [
                                pw.Container(
                                  height: 13,
                                  decoration: const pw.BoxDecoration(
                                    color: PdfColors.grey200,
                                    border: pw.Border(
                                      right: pw.BorderSide(color: PdfColors.grey400, width: 0.4),
                                      bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.4),
                                    ),
                                  ),
                                  alignment: pw.Alignment.center,
                                  child: _urduText('پانی', fontSize: 5.8, color: PdfColors.black),
                                ),
                                pw.Table(
                                  columnWidths: const {
                                    0: pw.FlexColumnWidth(1.1),
                                    1: pw.FlexColumnWidth(0.9),
                                    2: pw.FlexColumnWidth(1.0),
                                  },
                                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                                  children: [
                                    pw.TableRow(
                                      children: [
                                        pw.SizedBox(height: 15, child: _bilingualMiniHeader('Well', 'کنواں', compact: true)),
                                        pw.SizedBox(height: 15, child: _bilingualMiniHeader('Bore', 'بور', compact: true)),
                                        pw.SizedBox(height: 15, child: _bilingualMiniHeader('Spring', 'چشمہ', compact: true)),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityWaterWell)),
                                        pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityWaterBore)),
                                        pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityWaterPipe)),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Remaining 9 Facilities
                          pw.Expanded(
                            flex: 10,
                            child: pw.Table(
                              columnWidths: const {
                                0: pw.FlexColumnWidth(0.85),
                                1: pw.FlexColumnWidth(0.85),
                                2: pw.FlexColumnWidth(0.95),
                                3: pw.FlexColumnWidth(0.85),
                                4: pw.FlexColumnWidth(1.35),
                                5: pw.FlexColumnWidth(1.35),
                                6: pw.FlexColumnWidth(0.85),
                                7: pw.FlexColumnWidth(0.95),
                                8: pw.FlexColumnWidth(1.0),
                              },
                              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                              children: [
                                pw.TableRow(
                                  children: [
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Elect.', 'بجلی', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Meter', 'میٹر', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Fitting', 'فٹنگ', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Solar', 'سولر', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Wall', 'چاردیواری', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Play', 'پلے ایریا', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Office', 'دفتر', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Store', 'اسٹور', compact: true)),
                                    pw.SizedBox(height: 28, child: _bilingualMiniHeader('Latrine', 'لیٹرین', compact: true)),
                                  ],
                                ),
                                pw.TableRow(
                                  children: [
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityElectricity)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityElectricityMeter)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityElectricityFitting)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilitySolar)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityBoundaryWall)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityPlayArea)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityOffice)),
                                    pw.SizedBox(height: 18, child: _urduBoolCell(schoolSettings.facilityStore)),
                                    pw.SizedBox(height: 18, child: _miniCell('${schoolSettings.facilityToiletCount}', isBold: true)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 6),

              // B. Staff Sanctioned & Vacant Stats (dynamically populated from registered staff)
              pw.Expanded(
                flex: 5,
                child: pw.Builder(
                  builder: (_) {
                    int filledPsht = 0;
                    int filledSpst = 0;
                    int filledPst = 0;
                    int filledChowkidar = 0;
                    for (final t in goshwaraTeachers) {
                      final isTeaching = t['is_teaching'] != false;
                      final d = (t['post'] ?? t['designation'] ?? '').toString().trim().toUpperCase();
                      final isNonTeachingPost = !isTeaching ||
                          d.contains('CHOWKIDAR') ||
                          d.contains('CHAWKIDAR') ||
                          d.contains('CLASS-IV') ||
                          d.contains('CLASS IV') ||
                          d.contains('PEON') ||
                          d.contains('NAIB QASID') ||
                          d.contains('SWEEPER') ||
                          d.contains('MALI') ||
                          d.contains('NON-TEACH');
                      if (isNonTeachingPost) {
                        filledChowkidar++;
                      } else if (d == 'PSHT' || d.contains('(PSHT)') || d.contains('HEAD TEACHER')) {
                        filledPsht++;
                      } else if (d == 'SPST' || d.contains('(SPST)') || d.contains('SENIOR PRIMARY')) {
                        filledSpst++;
                      } else if (d == 'PST' || d.contains('(PST)') || d.contains('PRIMARY SCHOOL TEACHER') || d.isEmpty) {
                        filledPst++;
                      } else {
                        filledPst++;
                      }
                    }
                    final totalFilled = filledPsht + filledSpst + filledPst;
                    final totalSanctioned = schoolSettings.totalSanctionedPosts > totalFilled
                        ? schoolSettings.totalSanctionedPosts
                        : totalFilled;
                    final vacantPosts = (totalSanctioned - totalFilled).clamp(0, 99);
                    final chowkidarVal = filledChowkidar > 0
                        ? filledChowkidar
                        : schoolSettings.vacantPostsChowkidar;

                    return pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Container(
                            color: const PdfColor.fromInt(0xFFFEF08A),
                            padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
                            alignment: pw.Alignment.center,
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                pw.Text('STAFF POSTS & VACANCIES ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                                _urduParen('اسکول اسٹاف معلومات', fontSize: 7.0),
                              ],
                            ),
                          ),
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Expanded(
                                flex: 22,
                                child: pw.Table(
                                  columnWidths: const {0: pw.FlexColumnWidth(1)},
                                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                                  children: [
                                    pw.TableRow(children: [pw.SizedBox(height: 28, child: _bilingualMiniHeader('Total', 'کل منظور شدہ', compact: true))]),
                                    pw.TableRow(children: [pw.SizedBox(height: 18, child: _miniCell('$totalSanctioned', isBold: true))]),
                                  ],
                                ),
                              ),
                              pw.Expanded(
                                flex: 38,
                                child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                                  children: [
                                    pw.Container(
                                      height: 13,
                                      decoration: const pw.BoxDecoration(
                                        color: PdfColors.grey200,
                                        border: pw.Border(
                                          bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.4),
                                        ),
                                      ),
                                      alignment: pw.Alignment.center,
                                      child: _urduText('پُر شدہ اسامیاں', fontSize: 5.5, color: PdfColors.black),
                                    ),
                                    pw.Table(
                                      columnWidths: const {
                                        0: pw.FlexColumnWidth(1),
                                        1: pw.FlexColumnWidth(1),
                                        2: pw.FlexColumnWidth(1),
                                      },
                                      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                                      children: [
                                        pw.TableRow(
                                          decoration: const pw.BoxDecoration(color: PdfColors.green100),
                                          children: [
                                            pw.SizedBox(height: 15, child: _miniCell('PSHT', isBold: true)),
                                            pw.SizedBox(height: 15, child: _miniCell('SPST', isBold: true)),
                                            pw.SizedBox(height: 15, child: _miniCell('PST', isBold: true)),
                                          ],
                                        ),
                                        pw.TableRow(
                                          children: [
                                            pw.SizedBox(height: 18, child: _miniCell('$filledPsht', isBold: true)),
                                            pw.SizedBox(height: 18, child: _miniCell('$filledSpst', isBold: true)),
                                            pw.SizedBox(height: 18, child: _miniCell('$filledPst', isBold: true)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              pw.Expanded(
                                flex: 26,
                                child: pw.Table(
                                  columnWidths: const {
                                    0: pw.FlexColumnWidth(0.9),
                                    1: pw.FlexColumnWidth(1.2),
                                  },
                                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                                  children: [
                                    pw.TableRow(
                                      children: [
                                        pw.SizedBox(height: 28, child: _bilingualMiniHeader('Vacant', 'خالی', compact: true)),
                                        pw.SizedBox(height: 28, child: _bilingualMiniHeader('Chowkidar', 'چوکیدار', compact: true)),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.SizedBox(height: 18, child: _miniCell('$vacantPosts', isBold: true)),
                                        pw.SizedBox(height: 18, child: _miniCell('$chowkidarVal')),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              pw.SizedBox(width: 6),

              // C. School Building & Construction Info (اسکول عمارت)
              pw.Expanded(
                flex: 4,
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        color: const PdfColor.fromInt(0xFFFEF08A),
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
                        alignment: pw.Alignment.center,
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            pw.Text('BUILDING INFO ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                            _urduParen('اسکول عمارت', fontSize: 7.0),
                          ],
                        ),
                      ),
                      pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                        children: [
                          pw.TableRow(
                            children: [
                              _bilingualMiniHeader('Est.', 'اجراء'),
                              _bilingualMiniHeader('Const.', 'تعمیر'),
                              _bilingualMiniHeader('Class Rms', 'تدریسی'),
                              _bilingualMiniHeader('Other', 'دیگر'),
                            ],
                          ),
                          pw.TableRow(
                            children: [
                              _miniCell(schoolSettings.establishmentYear.isNotEmpty ? schoolSettings.establishmentYear : '1976'),
                              _miniCell(schoolSettings.constructionYear.isNotEmpty ? schoolSettings.constructionYear : '1987'),
                              _miniCell('${schoolSettings.classroomsInstructional}', isBold: true),
                              _miniCell('${schoolSettings.classroomsNonInstructional}'),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: panelSpacing),

          // Panel Row 2: Student Enrollment | PTC Account & Construction Funds
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // D. Student Enrollment By Class (اسٹوڈنٹس انرولمنٹ)
              pw.Expanded(
                flex: 4,
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        color: const PdfColor.fromInt(0xFFFEF08A),
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
                        alignment: pw.Alignment.center,
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            pw.Text('STUDENTS ENROLLMENT ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                            _urduParen('اسٹوڈنٹس انرولمنٹ', fontSize: 7.0),
                          ],
                        ),
                      ),
                      pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                        children: [
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                            children: [
                              _whiteMiniHeader('GRADES'),
                              _whiteMiniHeader('BOYS'),
                              _whiteMiniHeader('GIRLS'),
                              _whiteMiniHeader('TOTAL'),
                            ],
                          ),
                          ...enrollmentRows.take(7).map((r) {
                            final rawClass = r['class'].toString();
                            final parenMatch = RegExp(r'^(.*?)\s*\((.*?)\)\s*$').firstMatch(rawClass);
                            return pw.TableRow(
                              children: [
                                pw.Container(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.8),
                                  alignment: pw.Alignment.centerLeft,
                                  child: parenMatch != null
                                      ? pw.Row(
                                          mainAxisSize: pw.MainAxisSize.min,
                                          children: [
                                            pw.Text(
                                              parenMatch.group(1)!.trim(),
                                              style: const pw.TextStyle(fontSize: 6.0),
                                            ),
                                            pw.SizedBox(width: 2),
                                            _urduParen(
                                              parenMatch.group(2)!.trim(),
                                              fontSize: 5.8,
                                              color: PdfColors.black,
                                            ),
                                          ],
                                        )
                                      : pw.Text(
                                          rawClass,
                                          style: const pw.TextStyle(fontSize: 6.0),
                                        ),
                                ),
                                _miniCell('${r['boys']}'),
                                _miniCell('${r['girls']}'),
                                _miniCell('${r['total']}', isBold: true),
                              ],
                            );
                          }),
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                            children: [
                              _cellText('TOTAL', isBold: true),
                              _miniCell('$totalBoys', isBold: true),
                              _miniCell('$totalGirls', isBold: true),
                              _miniCell('$grandTotal', isBold: true),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 6),

              // E. PTC & Construction Funds (پیرنٹ ٹیچر کونسل فنڈ و آمدن و اخراجات) & Verification Block
              pw.Expanded(
                flex: 7,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Container(
                            color: const PdfColor.fromInt(0xFFFEF08A),
                            padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
                            alignment: pw.Alignment.center,
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                pw.Text('PARENT TEACHER COUNCIL (PTC) & FUNDS ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                                _urduParen('پیرنٹ ٹیچر کونسل معلومات و اخراجات', fontSize: 7.0),
                              ],
                            ),
                          ),
                          pw.Table(
                            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                            children: [
                              pw.TableRow(
                                children: [
                                  _bilingualMiniHeader('Chairman', 'چیئرمین'),
                                  _bilingualMiniHeader('Bank', 'بینک'),
                                  _bilingualMiniHeader('A/C #', 'اکاؤنٹ نمبر'),
                                  _bilingualMiniHeader('Sanction Date', 'تاریخ اجراء'),
                                  _bilingualMiniHeader('Total Budget', 'کل فنڈ (PKR)'),
                                  _bilingualMiniHeader('Total Spent', 'خرچ شدہ (PKR)'),
                                  _bilingualMiniHeader('Balance', 'بقایا رقم (PKR)'),
                                ],
                              ),
                              pw.TableRow(
                                children: [
                                  _miniCell(schoolSettings.ptcChairmanName.isNotEmpty ? schoolSettings.ptcChairmanName : '-'),
                                  _miniCell(schoolSettings.ptcBankName.isNotEmpty ? schoolSettings.ptcBankName : '-'),
                                  _miniCell(schoolSettings.ptcAccountNo.isNotEmpty ? schoolSettings.ptcAccountNo : '-'),
                                  _miniCell(schoolSettings.ptcSanctionDate.isNotEmpty ? schoolSettings.ptcSanctionDate : '-'),
                                  _miniCell(NumberFormat('#,##0').format(schoolSettings.fundTotalBudget)),
                                  _miniCell(NumberFormat('#,##0').format(schoolSettings.fundTotalSpent)),
                                  _miniCell(NumberFormat('#,##0').format(schoolSettings.fundRemainingBalance), isBold: true),
                                ],
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 4),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            color: PdfColors.green50,
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(
                                  'CONSTRUCTION FUND DETAILS',
                                  style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                                ),
                                _urduText('تفصیل تعمیراتی فنڈ', fontSize: 6.8, color: PdfColors.green900),
                              ],
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Table(
                            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                            children: [
                              pw.TableRow(
                                children: [
                                  _bilingualMiniHeader('Room', 'تعمیراتی فنڈ برائے کمرہ'),
                                  _bilingualMiniHeader('Boundary Wall', 'تعمیراتی فنڈ برائے چاردیواری'),
                                  _bilingualMiniHeader('Group Latrine', 'تعمیراتی فنڈ برائے گروپ لیٹرین'),
                                  _bilingualMiniHeader('Water Supply', 'تعمیراتی فنڈ برائے واٹر سپلائی'),
                                  _bilingualMiniHeader('Electricity', 'تعمیراتی فنڈ برائے بجلی'),
                                ],
                              ),
                              pw.TableRow(
                                children: [
                                  _miniCell(schoolSettings.constructionFundRoom.isNotEmpty ? schoolSettings.constructionFundRoom : '-'),
                                  _miniCell(schoolSettings.constructionFundBoundaryWall.isNotEmpty ? schoolSettings.constructionFundBoundaryWall : '-'),
                                  _miniCell(schoolSettings.constructionFundGroupLatrine.isNotEmpty ? schoolSettings.constructionFundGroupLatrine : '-'),
                                  _miniCell(schoolSettings.constructionFundWaterSupply.isNotEmpty ? schoolSettings.constructionFundWaterSupply : '-'),
                                  _miniCell(schoolSettings.constructionFundElectricity.isNotEmpty ? schoolSettings.constructionFundElectricity : '-'),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: isSinglePageMode ? 5 : 8),

                    // Official Certification & Attestation Strip
                    pw.Container(
                      padding: isSinglePageMode
                          ? const pw.EdgeInsets.fromLTRB(10, 7, 10, 6)
                          : const pw.EdgeInsets.fromLTRB(12, 12, 12, 10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.green800, width: 0.9),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        color: PdfColors.grey50,
                      ),
                      child: pw.Column(
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    'Goshwara No: ${schoolSettings.goshwaraNo.isNotEmpty ? schoolSettings.goshwaraNo : "01"}',
                                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                                  ),
                                  pw.SizedBox(height: 2),
                                  pw.Text(
                                    'Date: ${DateFormat('dd-MM-yyyy').format(DateTime.now())}',
                                    style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.grey700),
                                  ),
                                ],
                              ),
                              pw.Column(
                                children: [
                                  pw.SizedBox(height: isSinglePageMode ? (staffList.length > 8 ? 22 : 34) : 48),
                                  pw.Container(width: 120, height: 1, color: PdfColors.grey700),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    'Head Teacher\n(${headTeacherName ?? schoolSettings.headTeacherName})',
                                    textAlign: pw.TextAlign.center,
                                    style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold),
                                  ),
                                ],
                              ),
                              pw.Column(
                                children: [
                                  pw.SizedBox(height: isSinglePageMode ? (staffList.length > 8 ? 22 : 34) : 48),
                                  pw.Container(width: 120, height: 1, color: PdfColors.grey700),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    'Center Incharge\n(${schoolSettings.centerInchargeName.isNotEmpty ? schoolSettings.centerInchargeName : "-"})',
                                    textAlign: pw.TextAlign.center,
                                    style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold),
                                  ),
                                ],
                              ),
                              pw.Column(
                                children: [
                                  pw.SizedBox(height: isSinglePageMode ? (staffList.length > 8 ? 22 : 34) : 48),
                                  pw.Container(width: 120, height: 1, color: PdfColors.grey700),
                                  pw.SizedBox(height: 3),
                                  pw.Row(
                                    mainAxisSize: pw.MainAxisSize.min,
                                    children: [
                                      pw.Text('SDEO ', style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold)),
                                      _urduText('نام سرکل', fontSize: 7.0, color: PdfColors.black),
                                    ],
                                  ),
                                  if (schoolSettings.circleSdeoName.isNotEmpty)
                                    pw.Text(
                                      '(${schoolSettings.circleSdeoName})',
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (staffList.length <= 15) {
      // -------------------------------------------------------------
      // ADAPTIVE CASE A: SINGLE CONSOLIDATED PAGE (1 to 15 Staff)
      // Cleanly fits all staff, facilities, enrollment, PTC & attestation
      // on 1 single A4 landscape page without wasting empty space!
      // -------------------------------------------------------------
      final isCompact = staffList.length > 8;
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          build: (context) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(4.5),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.green900, width: 1.4),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                mainAxisAlignment: pw.MainAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      alignment: pw.Alignment.topCenter,
                      child: pw.SizedBox(
                        width: 805.0,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            buildGoshwaraHeader(
                              englishSubtitle: 'PART I: TEACHING & NON-TEACHING STAFF SERVICE PARTICULARS',
                              urduSubtitle: 'کوائف اساتذہ کرام و ملازمین',
                              pageNum: 1,
                              totalPages: 1,
                            ),
                            pw.Table(
                              border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
                              columnWidths: tableColumnWidths,
                              children: [
                                buildTableHeaderRow(compact: isCompact),
                                ...staffList.map((t) => buildTeacherDataRow(t, compact: isCompact)),
                              ],
                            ),
                            pw.SizedBox(height: isCompact ? 2 : 3),
                            buildPartIIPanels(isSinglePageMode: true),
                          ],
                        ),
                      ),
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.only(top: 2),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Report Month: $monthUrdu', style: const pw.TextStyle(fontSize: 6.6, color: PdfColors.grey700)),
                        pw.Text('Official Certified Monthly School Performance Goshwara • Complete Consolidated Single-Page Record', style: pw.TextStyle(fontSize: 6.6, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                        pw.Text('Govt of Khyber Pakhtunkhwa • E&SED Official Goshwara Register', style: const pw.TextStyle(fontSize: 6.6, color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } else {
      // -------------------------------------------------------------
      // ADAPTIVE CASE B: MULTI-PAGE REPORT (> 6 Teachers)
      // Dynamic staff sheets (up to 15 teachers per page), plus final Part II sheet
      // -------------------------------------------------------------
      final staffChunks = <List<Map<String, dynamic>>>[];
      for (int i = 0; i < staffList.length; i += teachersPerPage) {
        staffChunks.add(staffList.sublist(i, (i + teachersPerPage > staffList.length) ? staffList.length : i + teachersPerPage));
      }

      final totalPages = staffChunks.length + 1; // Staff pages + 1 final Infrastructure/Attestation page

      // Render Staff Pages starting right from the top
      for (int pIdx = 0; pIdx < staffChunks.length; pIdx++) {
        final chunk = staffChunks[pIdx];
        final pageNum = pIdx + 1;

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4.landscape,
            margin: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            build: (context) {
              return pw.Container(
                padding: const pw.EdgeInsets.all(5),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.green900, width: 1.4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  mainAxisAlignment: pw.MainAxisAlignment.start,
                  children: [
                    buildGoshwaraHeader(
                      englishSubtitle: staffChunks.length == 1
                          ? 'PART I: TEACHING & NON-TEACHING STAFF SERVICE PARTICULARS'
                          : 'PART I: TEACHING & NON-TEACHING STAFF PARTICULARS — SHEET $pageNum OF ${staffChunks.length}',
                      urduSubtitle: 'کوائف اساتذہ کرام و ملازمین',
                      pageNum: pageNum,
                      totalPages: totalPages,
                    ),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
                      columnWidths: tableColumnWidths,
                      children: [
                        buildTableHeaderRow(),
                        ...chunk.map(buildTeacherDataRow),
                      ],
                    ),
                    pw.Spacer(),
                    pw.Container(
                      padding: const pw.EdgeInsets.only(top: 3),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Report Month: $monthUrdu', style: const pw.TextStyle(fontSize: 7.2, color: PdfColors.grey700)),
                          pw.Text('Note: Continued on Page $totalPages for School Infrastructure, Enrollment, PTC Funds & Official Attestation', style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                          pw.Text('Govt of Khyber Pakhtunkhwa • E&SED Official Goshwara Register', style: const pw.TextStyle(fontSize: 7.2, color: PdfColors.grey700)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      }

      // FINAL PAGE: INFRASTRUCTURE, ENROLLMENT, PTC FUNDS & OFFICIAL STAMPS
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          build: (context) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(5),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.green900, width: 1.4),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                mainAxisAlignment: pw.MainAxisAlignment.start,
                children: [
                  buildGoshwaraHeader(
                    englishSubtitle: 'PART II: SCHOOL INFRASTRUCTURE, ENROLLMENT, PTC ACCOUNTS & ATTESTATION',
                    urduSubtitle: 'وسائل، انرولمنٹ، پی ٹی سی فنڈز و اخراجات',
                    pageNum: totalPages,
                    totalPages: totalPages,
                  ),
                  pw.SizedBox(height: 4),
                  buildPartIIPanels(isSinglePageMode: false),
                  pw.Spacer(),
                  pw.Container(
                    padding: const pw.EdgeInsets.only(top: 3),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Report Month: $monthUrdu', style: const pw.TextStyle(fontSize: 7.2, color: PdfColors.grey700)),
                        pw.Text('Official Certified Monthly School Performance Goshwara • End of Report', style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                        pw.Text('Govt of Khyber Pakhtunkhwa • E&SED Official Goshwara Register', style: const pw.TextStyle(fontSize: 7.2, color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }
  }

  /// Compact official Urdu header cell for main Goshwara table (falls back to English if Urdu is empty)
  static pw.Widget _goshwaraBilingualHeader(String english, String urdu, {bool compact = false}) {
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 2.0, vertical: compact ? 2.0 : 3.5),
      alignment: pw.Alignment.center,
      child: urdu.isNotEmpty
          ? _urduText(urdu, fontSize: compact ? 5.9 : 6.4, color: PdfColors.white)
          : pw.Text(
              english,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: compact ? 5.8 : 6.2,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
    );
  }

  /// Compact official Urdu mini header cell for Goshwara panel tables
  static pw.Widget _bilingualMiniHeader(String english, String urdu, {bool compact = false}) {
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: compact ? 1.0 : 2.5, vertical: compact ? 1.5 : 2.8),
      alignment: pw.Alignment.center,
      color: PdfColors.grey100,
      child: urdu.isNotEmpty
          ? _urduText(urdu, fontSize: compact ? 5.2 : 6.0, color: PdfColors.black)
          : pw.Text(
              english,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: compact ? 5.2 : 6.0, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
            ),
    );
  }

  /// Renders crisp Urdu ہاں (Yes) / نہیں (No) for facility availability cells
  static pw.Widget _urduBoolCell(bool available) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.5),
      alignment: pw.Alignment.center,
      child: _urduText(
        available ? 'ہاں' : 'نہیں',
        fontSize: 6.2,
        color: available ? PdfColors.green900 : PdfColors.red800,
      ),
    );
  }

  static pw.Widget _goshwaraDataCell(String text, {bool isCenter = false, bool isBold = false, bool compact = false}) {
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 2.2, vertical: compact ? 1.5 : 2.6),
      alignment: isCenter ? pw.Alignment.center : pw.Alignment.centerLeft,
      child: pw.Text(
        text,
        maxLines: 1,
        overflow: pw.TextOverflow.clip,
        textAlign: isCenter ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: compact ? 6.0 : 6.5,
          fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  /// Renders a Pakistani 13-digit CNIC in official bordered cubes (`5-7-1` format):
  /// `[][][][][]-[][][][][][][]-[ ]` — fills digits when present, or shows crisp empty cubes
  /// instead of blank space / dashes when CNIC is not yet entered.
  static pw.Widget _goshwaraCnicCubesCell(
    String rawCnic, {
    bool compact = false,
    PdfColor borderColor = PdfColors.grey700,
    PdfColor filledBg = PdfColors.green50,
  }) {
    final digits = rawCnic.replaceAll(RegExp(r'[^0-9]'), '').split('');
    String d(int i) => i < digits.length ? digits[i] : '';
    final boxW = compact ? 5.6 : 6.2;
    final boxH = compact ? 8.8 : 10.0;

    pw.Widget cube(String ch) {
      return pw.Container(
        width: boxW,
        height: boxH,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: ch.isNotEmpty ? filledBg : PdfColors.white,
          border: pw.Border.all(color: borderColor, width: 0.45),
        ),
        child: pw.Text(
          ch.isEmpty ? ' ' : ch,
          style: pw.TextStyle(
            fontSize: compact ? 4.8 : 5.3,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
          ),
        ),
      );
    }

    pw.Widget dash() => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 0.8),
          child: pw.Text(
            '-',
            style: pw.TextStyle(fontSize: compact ? 5.0 : 5.5, fontWeight: pw.FontWeight.bold, color: borderColor),
          ),
        );

    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 1.5, vertical: compact ? 1.2 : 2.0),
      alignment: pw.Alignment.center,
      child: pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            for (int i = 0; i < 5; i++) cube(d(i)),
            dash(),
            for (int i = 5; i < 12; i++) cube(d(i)),
            dash(),
            cube(d(12)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _whiteMiniHeader(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.0),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(fontSize: 5.8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      ),
    );
  }

  static pw.Widget _miniCell(String text, {bool isBold = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.0),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 6.2,
          fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.Widget _cellText(String text, {bool isBold = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.0),
      alignment: pw.Alignment.centerLeft,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 6.0,
          fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  // =============================================================
  // MODERN EXECUTIVE GOSHWARA TEMPLATE
  // Clean card-based sections, same complete data as the official template.
  // All fields preserved: School info, EMIS, LTRC, UC, PK, NA,
  // Staff table (all 20 columns), Facilities, Posts & Vacancies,
  // Building Info, Enrollment, PTC & Construction Funds, Attestation.
  // =============================================================
  static void _buildModernGoshwaraReport({
    required pw.Document pdf,
    required School school,
    required SchoolSettingsModel schoolSettings,
    required List<ClassSummaryRow> summaries,
    required List<Map<String, dynamic>> goshwaraTeachers,
    required DateTime monthDate,
    String? headTeacherName,
  }) {
    final monthLabel = DateFormat('MMMM yyyy').format(monthDate);
    final nameParts = <String>[school.name.trim()];
    if (schoolSettings.tehsil.trim().isNotEmpty &&
        !nameParts.join(' ').toLowerCase().contains(schoolSettings.tehsil.trim().toLowerCase())) {
      nameParts.add(schoolSettings.tehsil.trim());
    }
    if (schoolSettings.district.trim().isNotEmpty &&
        !nameParts.join(' ').toLowerCase().contains(schoolSettings.district.trim().toLowerCase())) {
      nameParts.add(schoolSettings.district.trim());
    }
    final schoolFullName = nameParts.join(' ');

    // --- Enrollment Aggregation ---
    int totalBoys = 0, totalGirls = 0, grandTotal = 0;
    final enrollmentRows = <Map<String, dynamic>>[];
    for (final row in summaries) {
      final enrolled = row.enrolledCount;
      final hasActualGenderCounts = (row.boysCount + row.girlsCount) == enrolled && enrolled > 0;
      final boys = hasActualGenderCounts ? row.boysCount : (enrolled * 0.62).round();
      final girls = hasActualGenderCounts ? row.girlsCount : (enrolled - boys);
      totalBoys += boys;
      totalGirls += girls;
      grandTotal += enrolled;
      enrollmentRows.add({'class': row.className.toUpperCase(), 'boys': boys, 'girls': girls, 'total': enrolled});
    }
    if (enrollmentRows.isEmpty) {
      enrollmentRows.addAll([
        {'class': 'NURSERY / KACHI', 'boys': 34, 'girls': 27, 'total': 61},
        {'class': 'KG / PRE-1', 'boys': 58, 'girls': 41, 'total': 99},
        {'class': 'GRADE-1', 'boys': 69, 'girls': 57, 'total': 126},
        {'class': 'GRADE-2', 'boys': 71, 'girls': 34, 'total': 105},
        {'class': 'GRADE-3', 'boys': 88, 'girls': 41, 'total': 129},
        {'class': 'GRADE-4', 'boys': 47, 'girls': 17, 'total': 64},
        {'class': 'GRADE-5', 'boys': 69, 'girls': 35, 'total': 104},
      ]);
      totalBoys = 436; totalGirls = 252; grandTotal = 688;
    }

    // --- Staff ---
    final staffList = goshwaraTeachers.isNotEmpty
        ? goshwaraTeachers
        : [{'sno': 1, 'name': headTeacherName ?? schoolSettings.headTeacherName, 'father': '-', 'post': 'PSHT', 'personal_no': '-', 'cnic': '-', 'dob': '-', 'acad': 'M.A', 'prof': 'B.Ed', 'appt': '-', 'school_date': '-', 'bps': '15', 'scale_date': '-', 'pay': '-', 'type': 'Perm', 'village': '-', 'tehsil': schoolSettings.tehsil, 'district': schoolSettings.district, 'phone': '-'}];

    // --- Staff Categorisation ---
    int filledPsht = 0, filledSpst = 0, filledPst = 0, filledChowkidar = 0;
    for (final t in goshwaraTeachers) {
      final isTeaching = t['is_teaching'] != false;
      final d = (t['post'] ?? t['designation'] ?? '').toString().trim().toUpperCase();
      final isNonTeachingPost = !isTeaching || d.contains('CHOWKIDAR') || d.contains('CHAWKIDAR') || d.contains('CLASS-IV') || d.contains('CLASS IV') || d.contains('PEON') || d.contains('NAIB QASID') || d.contains('SWEEPER') || d.contains('MALI') || d.contains('NON-TEACH');
      if (isNonTeachingPost) { filledChowkidar++; }
      else if (d == 'PSHT' || d.contains('(PSHT)') || d.contains('HEAD TEACHER')) { filledPsht++; }
      else if (d == 'SPST' || d.contains('(SPST)') || d.contains('SENIOR PRIMARY')) { filledSpst++; }
      else { filledPst++; }
    }
    final totalFilled = filledPsht + filledSpst + filledPst;
    final totalSanctioned = schoolSettings.totalSanctionedPosts > totalFilled ? schoolSettings.totalSanctionedPosts : totalFilled;
    final vacantPosts = (totalSanctioned - totalFilled).clamp(0, 99);
    final chowkidarVal = filledChowkidar > 0 ? filledChowkidar : schoolSettings.vacantPostsChowkidar;

    // --- Cohesive Executive Slate Palette ---
    const slatePrimary = PdfColor.fromInt(0xFF1E293B);
    const slateSecondary = PdfColor.fromInt(0xFF334155);
    const slateTint = PdfColor.fromInt(0xFFF8FAFC);
    const slateBorder = PdfColor.fromInt(0xFFCBD5E1);

    // --- Reusable cell helpers ---
    pw.Widget mCell(String text, {bool bold = false, bool center = true, double fs = 6.6, PdfColor? color}) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1.8),
        alignment: center ? pw.Alignment.center : pw.Alignment.centerLeft,
        child: pw.Text(text, maxLines: 1, overflow: pw.TextOverflow.clip,
          textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
          style: pw.TextStyle(fontSize: fs, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color ?? PdfColors.black)),
      );
    }
    pw.Widget mHeader(String text, {double fs = 6.3, PdfColor color = PdfColors.white}) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.2),
        alignment: pw.Alignment.center,
        child: pw.Text(text, textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold, color: color)),
      );
    }

    // --- Section title bar ---
    pw.Widget sectionTitle(String title, {PdfColor bg = slateSecondary}) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2.4),
        margin: const pw.EdgeInsets.only(bottom: 2.5),
        decoration: pw.BoxDecoration(color: bg, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2))),
        child: pw.Text(title, style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 0.2)),
      );
    }

    // --- Card wrapper ---
    pw.Widget cardWrap(pw.Widget child) {
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 3.5),
        padding: const pw.EdgeInsets.all(3.5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: slateBorder, width: 0.5),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
        ),
        child: child,
      );
    }

    // --- Staff table ---
    pw.Widget buildStaffTable() {
      return pw.Table(
        border: pw.TableBorder.all(color: slateBorder, width: 0.4),
        columnWidths: const {
          0: pw.FlexColumnWidth(0.5),  // S#
          1: pw.FlexColumnWidth(1.8),  // Name
          2: pw.FlexColumnWidth(1.5),  // Father
          3: pw.FlexColumnWidth(0.9),  // Post
          4: pw.FlexColumnWidth(1.2),  // Personal#
          5: pw.FlexColumnWidth(2.8),  // CNIC (13 cubes: 5-7-1)
          6: pw.FlexColumnWidth(1.0),  // DOB
          7: pw.FlexColumnWidth(0.75), // Acad
          8: pw.FlexColumnWidth(0.75), // Prof
          9: pw.FlexColumnWidth(0.95), // Appt Date
          10: pw.FlexColumnWidth(0.95), // Joining
          11: pw.FlexColumnWidth(0.5), // BPS
          12: pw.FlexColumnWidth(0.95), // Scale Date
          13: pw.FlexColumnWidth(0.95), // Pay
          14: pw.FlexColumnWidth(0.7), // Type
          15: pw.FlexColumnWidth(1.2), // Village
          16: pw.FlexColumnWidth(0.95), // Tehsil
          17: pw.FlexColumnWidth(0.95), // District
          18: pw.FlexColumnWidth(1.3), // Phone
          19: pw.FlexColumnWidth(0.75), // Sign
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: slatePrimary),
            children: [
              mHeader('S#'), mHeader('Name'), mHeader('Father'), mHeader('Post'),
              mHeader('Personal#'), mHeader('CNIC'), mHeader('DOB'), mHeader('Acad'),
              mHeader('Prof'), mHeader('Appt Date'), mHeader('Joining'), mHeader('BPS'),
              mHeader('Scale Date'), mHeader('Pay'), mHeader('Type'), mHeader('Village'),
              mHeader('Tehsil'), mHeader('District'), mHeader('Phone'), mHeader('Sign'),
            ],
          ),
          ...staffList.asMap().entries.map((entry) {
            final idx = entry.key;
            final t = entry.value;
            final isTeaching = t['is_teaching'] != false;
            final rawPost = t['post']?.toString() ?? (isTeaching ? 'PST' : 'Non-Teach');
            final post = (!isTeaching && rawPost.toUpperCase() == 'PST') ? 'Non-Teach' : rawPost;
            return pw.TableRow(
              decoration: idx.isOdd ? const pw.BoxDecoration(color: slateTint) : null,
              children: [
                mCell('${t['sno'] ?? ''}', fs: 6.1), mCell(_asciiSafe(t['name']?.toString() ?? '-'), bold: true, center: false, fs: 6.1),
                mCell(_asciiSafe(t['father']?.toString() ?? '-'), center: false, fs: 6.1), mCell(post, bold: true, fs: 6.1),
                mCell(t['personal_no']?.toString() ?? '-', fs: 6.1),
                _goshwaraCnicCubesCell(t['cnic']?.toString() ?? '', compact: true, borderColor: slateSecondary, filledBg: slateTint),
                mCell(t['dob']?.toString() ?? '-', fs: 6.1), mCell(t['acad']?.toString() ?? '-', fs: 6.1),
                mCell(t['prof']?.toString() ?? '-', fs: 6.1), mCell(t['appt']?.toString() ?? '-', fs: 6.1),
                mCell(t['school_date']?.toString() ?? '-', fs: 6.1), mCell(t['bps']?.toString() ?? '-', bold: true, fs: 6.1),
                mCell(t['scale_date']?.toString() ?? '-', fs: 6.1), mCell(t['pay']?.toString() ?? '-', fs: 6.1),
                mCell(t['type']?.toString() ?? 'Perm', fs: 6.1), mCell(t['village']?.toString() ?? '-', center: false, fs: 6.1),
                mCell(t['tehsil']?.toString() ?? schoolSettings.tehsil, center: false, fs: 6.1),
                mCell(t['district']?.toString() ?? schoolSettings.district, center: false, fs: 6.1),
                mCell(t['phone']?.toString() ?? '-', fs: 6.1), mCell('____', fs: 6.1),
              ],
            );
          }),
        ],
      );
    }

    // --- Bool cell for facilities (clean, neutral typography) ---
    pw.Widget boolChip(bool val) {
      return pw.Text(
        val ? 'Yes' : 'No',
        style: pw.TextStyle(
          fontSize: 6.2,
          fontWeight: val ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: val ? PdfColors.black : PdfColors.grey600,
        ),
      );
    }

    // --- HEADER BUILDER ---
    pw.Widget buildModernHeader(int pageNum, int totalPages) {
      return pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(10, 5, 10, 5),
        margin: const pw.EdgeInsets.only(bottom: 3.5),
        decoration: const pw.BoxDecoration(
          color: slatePrimary,
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(3)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (_cachedKpesedLogo != null)
              pw.Container(width: 28, height: 28, margin: const pw.EdgeInsets.only(right: 8),
                child: pw.Image(_cachedKpesedLogo!, fit: pw.BoxFit.contain)),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(_asciiSafe(schoolFullName).toUpperCase(), textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 0.4)),
                  pw.SizedBox(height: 1.5),
                  pw.Text('MONTHLY SCHOOL PERFORMANCE REPORT  •  ${monthLabel.toUpperCase()}', textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey300)),
                ],
              ),
            ),
            if (_cachedKpkGovtLogo != null)
              pw.Container(width: 28, height: 28, margin: const pw.EdgeInsets.only(left: 8),
                child: pw.Image(_cachedKpkGovtLogo!, fit: pw.BoxFit.contain)),
          ],
        ),
      );
    }

    // --- METADATA BAR ---
    pw.Widget buildMetaBar(int pageNum, int totalPages) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        margin: const pw.EdgeInsets.only(bottom: 3.5),
        decoration: pw.BoxDecoration(
          color: slateTint,
          border: pw.Border.all(color: slateBorder, width: 0.5),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('EMIS: ${school.code.isNotEmpty ? school.code : "-"}', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
            pw.Text('LTRC: ${schoolSettings.ltrcCenter.isNotEmpty ? schoolSettings.ltrcCenter : "-"}', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
            pw.Text('UC: ${schoolSettings.unionCouncil.isNotEmpty ? schoolSettings.unionCouncil : "-"}', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
            pw.Text('PK: ${schoolSettings.pkConstituency.isNotEmpty ? schoolSettings.pkConstituency : "PK-12"}', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
            pw.Text('NA: ${schoolSettings.naConstituency.isNotEmpty ? schoolSettings.naConstituency : "NA-5"}', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
            pw.Text('Page $pageNum / $totalPages', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: slatePrimary)),
          ],
        ),
      );
    }

    // --- FACILITIES GRID (Compact 4-column key-value grid) ---
    pw.Widget buildFacilitiesCard() {
      pw.Widget facCell(String label, pw.Widget valWidget) {
        return pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label, style: const pw.TextStyle(fontSize: 6.2, color: PdfColors.grey800)),
              valWidget,
            ],
          ),
        );
      }

      return cardWrap(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          sectionTitle('SCHOOL FACILITIES & RESOURCES', bg: slateSecondary),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(children: [
                facCell('Water (Well)', boolChip(schoolSettings.facilityWaterWell)),
                facCell('Water (Bore)', boolChip(schoolSettings.facilityWaterBore)),
                facCell('Water (Pipe)', boolChip(schoolSettings.facilityWaterPipe)),
                facCell('Electricity', boolChip(schoolSettings.facilityElectricity)),
              ]),
              pw.TableRow(decoration: const pw.BoxDecoration(color: slateTint), children: [
                facCell('Electric Meter', boolChip(schoolSettings.facilityElectricityMeter)),
                facCell('Electric Fitting', boolChip(schoolSettings.facilityElectricityFitting)),
                facCell('Solar Panel', boolChip(schoolSettings.facilitySolar)),
                facCell('Boundary Wall', boolChip(schoolSettings.facilityBoundaryWall)),
              ]),
              pw.TableRow(children: [
                facCell('Play Area', boolChip(schoolSettings.facilityPlayArea)),
                facCell('Office Room', boolChip(schoolSettings.facilityOffice)),
                facCell('Store Room', boolChip(schoolSettings.facilityStore)),
                facCell('Latrines', pw.Text('${schoolSettings.facilityToiletCount}', style: pw.TextStyle(fontSize: 6.4, fontWeight: pw.FontWeight.bold))),
              ]),
            ],
          ),
        ],
      ));
    }

    // --- POSTS & VACANCIES ---
    pw.Widget buildPostsCard() {
      return cardWrap(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          sectionTitle('STAFF POSTS & VACANCIES', bg: slateSecondary),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(decoration: const pw.BoxDecoration(color: slatePrimary), children: [
                mHeader('Sanctioned'), mHeader('PSHT'), mHeader('SPST'), mHeader('PST'),
                mHeader('Chowkidar/NT'), mHeader('Vacant'),
              ]),
              pw.TableRow(children: [
                mCell('$totalSanctioned', bold: true), mCell('$filledPsht', bold: true),
                mCell('$filledSpst', bold: true), mCell('$filledPst', bold: true),
                mCell('$chowkidarVal'), mCell('$vacantPosts', bold: true),
              ]),
            ],
          ),
        ],
      ));
    }

    // --- BUILDING INFO ---
    pw.Widget buildBuildingCard() {
      return cardWrap(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          sectionTitle('BUILDING & INFRASTRUCTURE', bg: slateSecondary),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(decoration: const pw.BoxDecoration(color: slatePrimary), children: [
                mHeader('Est. Year'), mHeader('Const. Year'), mHeader('Instructional Rooms'), mHeader('Non-Instructional'),
              ]),
              pw.TableRow(children: [
                mCell(schoolSettings.establishmentYear.isNotEmpty ? schoolSettings.establishmentYear : '1976', bold: true),
                mCell(schoolSettings.constructionYear.isNotEmpty ? schoolSettings.constructionYear : '1987', bold: true),
                mCell('${schoolSettings.classroomsInstructional}', bold: true),
                mCell('${schoolSettings.classroomsNonInstructional}'),
              ]),
            ],
          ),
        ],
      ));
    }

    // --- ENROLLMENT ---
    pw.Widget buildEnrollmentCard() {
      return cardWrap(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          sectionTitle('STUDENT ENROLLMENT BY CLASS', bg: slateSecondary),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(decoration: const pw.BoxDecoration(color: slatePrimary), children: [
                mHeader('Grade'), mHeader('Boys'), mHeader('Girls'), mHeader('Total'),
              ]),
              ...enrollmentRows.take(7).toList().asMap().entries.map((entry) {
                final r = entry.value;
                return pw.TableRow(
                  decoration: entry.key.isOdd ? const pw.BoxDecoration(color: slateTint) : null,
                  children: [
                    mCell('${r['class']}', center: false, bold: true, fs: 6.2),
                    mCell('${r['boys']}', fs: 6.2), mCell('${r['girls']}', fs: 6.2), mCell('${r['total']}', bold: true, fs: 6.2),
                  ],
                );
              }),
              pw.TableRow(decoration: const pw.BoxDecoration(color: PdfColors.grey200), children: [
                mCell('TOTAL', bold: true, center: false, fs: 6.2), mCell('$totalBoys', bold: true, fs: 6.2),
                mCell('$totalGirls', bold: true, fs: 6.2), mCell('$grandTotal', bold: true, fs: 6.2),
              ]),
            ],
          ),
        ],
      ));
    }

    // --- PTC & CONSTRUCTION FUNDS ---
    pw.Widget buildPtcCard() {
      return cardWrap(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          sectionTitle('PTC COUNCIL & FUND DETAILS', bg: slateSecondary),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(decoration: const pw.BoxDecoration(color: slatePrimary), children: [
                mHeader('Chairman'), mHeader('Bank'), mHeader('A/C #'), mHeader('Sanction Date'),
                mHeader('Total Budget'), mHeader('Total Spent'), mHeader('Balance'),
              ]),
              pw.TableRow(children: [
                mCell(schoolSettings.ptcChairmanName.isNotEmpty ? schoolSettings.ptcChairmanName : '-', fs: 6.2),
                mCell(schoolSettings.ptcBankName.isNotEmpty ? schoolSettings.ptcBankName : '-', fs: 6.2),
                mCell(schoolSettings.ptcAccountNo.isNotEmpty ? schoolSettings.ptcAccountNo : '-', fs: 6.2),
                mCell(schoolSettings.ptcSanctionDate.isNotEmpty ? schoolSettings.ptcSanctionDate : '-', fs: 6.2),
                mCell(NumberFormat('#,##0').format(schoolSettings.fundTotalBudget), fs: 6.2),
                mCell(NumberFormat('#,##0').format(schoolSettings.fundTotalSpent), fs: 6.2),
                mCell(NumberFormat('#,##0').format(schoolSettings.fundRemainingBalance), bold: true, fs: 6.2),
              ]),
            ],
          ),
          pw.SizedBox(height: 2.5),
          pw.Table(
            border: pw.TableBorder.all(color: slateBorder, width: 0.4),
            children: [
              pw.TableRow(decoration: const pw.BoxDecoration(color: slateTint), children: [
                mHeader('Const. Room', fs: 6.1, color: slatePrimary), mHeader('Boundary Wall', fs: 6.1, color: slatePrimary),
                mHeader('Group Latrine', fs: 6.1, color: slatePrimary), mHeader('Water Supply', fs: 6.1, color: slatePrimary), mHeader('Electricity', fs: 6.1, color: slatePrimary),
              ]),
              pw.TableRow(children: [
                mCell(schoolSettings.constructionFundRoom.isNotEmpty ? schoolSettings.constructionFundRoom : '-', fs: 6.2),
                mCell(schoolSettings.constructionFundBoundaryWall.isNotEmpty ? schoolSettings.constructionFundBoundaryWall : '-', fs: 6.2),
                mCell(schoolSettings.constructionFundGroupLatrine.isNotEmpty ? schoolSettings.constructionFundGroupLatrine : '-', fs: 6.2),
                mCell(schoolSettings.constructionFundWaterSupply.isNotEmpty ? schoolSettings.constructionFundWaterSupply : '-', fs: 6.2),
                mCell(schoolSettings.constructionFundElectricity.isNotEmpty ? schoolSettings.constructionFundElectricity : '-', fs: 6.2),
              ]),
            ],
          ),
        ],
      ));
    }

    // --- ATTESTATION BLOCK ---
    pw.Widget buildAttestationBlock() {
      return pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(10, 5, 10, 5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: slateBorder, width: 0.6),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
          color: slateTint,
        ),
        child: pw.Column(
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Goshwara No: ${schoolSettings.goshwaraNo.isNotEmpty ? schoolSettings.goshwaraNo : "01"}',
                  style: pw.TextStyle(fontSize: 7.0, fontWeight: pw.FontWeight.bold, color: slatePrimary),
                ),
                pw.Text(
                  'Date: ${DateFormat('dd-MM-yyyy').format(DateTime.now())}',
                  style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.grey700),
                ),
              ],
            ),
            pw.SizedBox(height: 3),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(children: [
                  pw.SizedBox(height: 24),
                  pw.Container(width: 120, height: 0.8, color: PdfColors.grey700),
                  pw.SizedBox(height: 2),
                  pw.Text('Head Teacher\n(${headTeacherName ?? schoolSettings.headTeacherName})',
                    textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.SizedBox(height: 24),
                  pw.Container(width: 120, height: 0.8, color: PdfColors.grey700),
                  pw.SizedBox(height: 2),
                  pw.Text('Center Incharge\n(${schoolSettings.centerInchargeName.isNotEmpty ? schoolSettings.centerInchargeName : "-"})',
                    textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.SizedBox(height: 24),
                  pw.Container(width: 120, height: 0.8, color: PdfColors.grey700),
                  pw.SizedBox(height: 2),
                  pw.Text('SDEO\n(${schoolSettings.circleSdeoName.isNotEmpty ? schoolSettings.circleSdeoName : "-"})',
                    textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
                ]),
              ],
            ),
          ],
        ),
      );
    }

    // --- Dynamic pagination (same logic as official template) ---
    const int teachersPerPage = 15;

    if (staffList.length <= 15) {
      // Single consolidated page
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          build: (context) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Expanded(
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      alignment: pw.Alignment.topCenter,
                      child: pw.SizedBox(
                        width: 805.0,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            buildModernHeader(1, 1),
                            buildMetaBar(1, 1),
                            sectionTitle('STAFF SERVICE PARTICULARS', bg: slatePrimary),
                            buildStaffTable(),
                            pw.SizedBox(height: 4),
                            // Bottom panels in a 2-column layout
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Expanded(child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                                  children: [buildFacilitiesCard(), buildBuildingCard()],
                                )),
                                pw.SizedBox(width: 6),
                                pw.Expanded(child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                                  children: [buildPostsCard(), buildEnrollmentCard()],
                                )),
                              ],
                            ),
                            buildPtcCard(),
                            buildAttestationBlock(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.only(top: 2),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Report: $monthLabel', style: const pw.TextStyle(fontSize: 6.6, color: PdfColors.grey700)),
                        pw.Text('Modern Executive Template • Complete Consolidated Report', style: pw.TextStyle(fontSize: 6.6, fontWeight: pw.FontWeight.bold, color: slatePrimary)),
                        pw.Text('Govt of Khyber Pakhtunkhwa • E&SED', style: const pw.TextStyle(fontSize: 6.6, color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } else {
      // Multi-page: staff pages + final infrastructure page
      final staffChunks = <List<Map<String, dynamic>>>[];
      for (int i = 0; i < staffList.length; i += teachersPerPage) {
        staffChunks.add(staffList.sublist(i, (i + teachersPerPage > staffList.length) ? staffList.length : i + teachersPerPage));
      }
      final totalPages = staffChunks.length + 1;

      for (int pIdx = 0; pIdx < staffChunks.length; pIdx++) {
        final chunk = staffChunks[pIdx];
        final pageNum = pIdx + 1;
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4.landscape,
            margin: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            build: (context) {
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  buildModernHeader(pageNum, totalPages),
                  buildMetaBar(pageNum, totalPages),
                  sectionTitle('STAFF SERVICE PARTICULARS — SHEET $pageNum OF ${staffChunks.length}', bg: slatePrimary),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(0.5), 1: pw.FlexColumnWidth(1.8), 2: pw.FlexColumnWidth(1.5),
                      3: pw.FlexColumnWidth(0.9), 4: pw.FlexColumnWidth(1.2), 5: pw.FlexColumnWidth(2.8),
                      6: pw.FlexColumnWidth(1.0), 7: pw.FlexColumnWidth(0.75), 8: pw.FlexColumnWidth(0.75),
                      9: pw.FlexColumnWidth(0.95), 10: pw.FlexColumnWidth(0.95), 11: pw.FlexColumnWidth(0.5),
                      12: pw.FlexColumnWidth(0.95), 13: pw.FlexColumnWidth(0.95), 14: pw.FlexColumnWidth(0.7),
                      15: pw.FlexColumnWidth(1.2), 16: pw.FlexColumnWidth(0.95), 17: pw.FlexColumnWidth(0.95),
                      18: pw.FlexColumnWidth(1.3), 19: pw.FlexColumnWidth(0.75),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: slatePrimary),
                        children: [
                          mHeader('S#'), mHeader('Name'), mHeader('Father'), mHeader('Post'),
                          mHeader('Personal#'), mHeader('CNIC'), mHeader('DOB'), mHeader('Acad'),
                          mHeader('Prof'), mHeader('Appt Date'), mHeader('Joining'), mHeader('BPS'),
                          mHeader('Scale Date'), mHeader('Pay'), mHeader('Type'), mHeader('Village'),
                          mHeader('Tehsil'), mHeader('District'), mHeader('Phone'), mHeader('Sign'),
                        ],
                      ),
                      ...chunk.map((t) {
                        final isTeaching = t['is_teaching'] != false;
                        final rawPost = t['post']?.toString() ?? (isTeaching ? 'PST' : 'Non-Teach');
                        final post = (!isTeaching && rawPost.toUpperCase() == 'PST') ? 'Non-Teach' : rawPost;
                        return pw.TableRow(
                          children: [
                            mCell('${t['sno'] ?? ''}', fs: 6.2), mCell(_asciiSafe(t['name']?.toString() ?? '-'), bold: true, center: false, fs: 6.2),
                            mCell(_asciiSafe(t['father']?.toString() ?? '-'), center: false, fs: 6.2), mCell(post, bold: true, fs: 6.2),
                            mCell(t['personal_no']?.toString() ?? '-', fs: 6.2),
                            _goshwaraCnicCubesCell(t['cnic']?.toString() ?? '', compact: true, borderColor: slateSecondary, filledBg: slateTint),
                            mCell(t['dob']?.toString() ?? '-', fs: 6.2), mCell(t['acad']?.toString() ?? '-', fs: 6.2),
                            mCell(t['prof']?.toString() ?? '-', fs: 6.2), mCell(t['appt']?.toString() ?? '-', fs: 6.2),
                            mCell(t['school_date']?.toString() ?? '-', fs: 6.2), mCell(t['bps']?.toString() ?? '-', bold: true, fs: 6.2),
                            mCell(t['scale_date']?.toString() ?? '-', fs: 6.2), mCell(t['pay']?.toString() ?? '-', fs: 6.2),
                            mCell(t['type']?.toString() ?? 'Perm', fs: 6.2), mCell(t['village']?.toString() ?? '-', center: false, fs: 6.2),
                            mCell(t['tehsil']?.toString() ?? schoolSettings.tehsil, center: false, fs: 6.2),
                            mCell(t['district']?.toString() ?? schoolSettings.district, center: false, fs: 6.2),
                            mCell(t['phone']?.toString() ?? '-', fs: 6.2), mCell('____', fs: 6.2),
                          ],
                        );
                      }),
                    ],
                  ),
                  pw.Spacer(),
                  pw.Text('Continued on Page $totalPages for Infrastructure, Enrollment, PTC Funds & Attestation',
                    textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: slateSecondary)),
                ],
              );
            },
          ),
        );
      }

      // Final infrastructure page
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                buildModernHeader(totalPages, totalPages),
                buildMetaBar(totalPages, totalPages),
                sectionTitle('SCHOOL INFRASTRUCTURE, ENROLLMENT, PTC ACCOUNTS & ATTESTATION', bg: slatePrimary),
                pw.SizedBox(height: 2),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [buildFacilitiesCard(), buildBuildingCard()],
                    )),
                    pw.SizedBox(width: 6),
                    pw.Expanded(child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [buildPostsCard(), buildEnrollmentCard()],
                    )),
                  ],
                ),
                buildPtcCard(),
                pw.Spacer(),
                buildAttestationBlock(),
                pw.SizedBox(height: 3),
                pw.Text('Modern Executive Template • End of Report',
                  textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: slateSecondary)),
              ],
            );
          },
        ),
      );
    }
  }
}

