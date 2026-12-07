import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/database/app_database.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/one_ui_toast.dart';
import '../../../data/repositories/student_repository.dart';
import '../../auth/auth_controller.dart';
import '../../students/views/student_status_governance_view.dart';
import '../../sync/sync_controller.dart';
import '../pdf_generator_service.dart';
import '../pdf_reports_controller.dart';

/// Official KP E&SED Permanent School-Wide Dakhil Kharij Register
/// (رجسٹر داخل خارج — Admission & Withdrawal Register / AWR).
/// Built with industry-standard SQLite pagination (infinite scroll), debounced search,
/// Stale-While-Revalidate cloud sync, race-condition guards, ascending numeric
/// Admission Number ordering, and light-red struck-off highlighting.
class DakhilKharijRegisterView extends StatefulWidget {
  const DakhilKharijRegisterView({super.key});

  @override
  State<DakhilKharijRegisterView> createState() => _DakhilKharijRegisterViewState();
}

class _DakhilKharijRegisterViewState extends State<DakhilKharijRegisterView> {
  static const int _pageSize = 30;

  final PdfReportsController _reportCtrl = Get.find<PdfReportsController>();
  final AuthController _authCtrl = Get.find<AuthController>();
  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();

  Timer? _searchDebounce;
  int _queryGeneration = 0; // Cancels stale async responses on rapid search/filter changes
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _isExporting = false;
  bool _hasMore = true;

  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all' | 'active' | 'slc_issued' | 'inactive'
  String _selectedClassId = 'all';

  int _totalCount = 0;
  int _activeCount = 0;
  int _slcCount = 0;
  int _struckCount = 0;
  int _filteredCount = 0;

  final List<Student> _entries = [];
  final Map<String, StudentExtendedInfoModel> _extMap = {};
  List<ClassesData> _classes = [];
  Map<String, String> _classNameById = {};
  School? _school;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _initAndLoad();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 260) {
      _loadNextPage();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      if (_searchQuery != value.trim()) {
        _searchQuery = value.trim();
        _reloadFromStart();
      }
    });
  }

  Future<void> _initAndLoad() async {
    final schoolId = _authCtrl.currentUser.value?.schoolId ?? '';
    if (schoolId.isEmpty) {
      if (mounted) setState(() => _isInitialLoading = false);
      return;
    }
    try {
      final repo = _reportCtrl.studentRepository;
      final school = await repo.getSchool(schoolId);
      final classes = await repo.getClasses(schoolId);
      if (mounted) {
        _school = school;
        _classes = classes;
        _classNameById = {for (final c in classes) c.id: c.name};
      }
      await _reloadFromStart();

      // Stale-While-Revalidate: silently sync latest records from cloud D1 in background
      if (Get.isRegistered<SyncController>()) {
        Get.find<SyncController>().syncNow(silent: true).then((_) {
          if (mounted) _reloadFromStart(showSpinner: false);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isInitialLoading = false);
    }
  }

  Future<void> _handleRefresh() async {
    if (Get.isRegistered<SyncController>()) {
      await Get.find<SyncController>().syncNow(silent: true);
    }
    await _reloadFromStart(showSpinner: false);
  }

  Future<void> _reloadFromStart({bool showSpinner = true}) async {
    final schoolId = _authCtrl.currentUser.value?.schoolId ?? '';
    if (schoolId.isEmpty) return;

    final gen = ++_queryGeneration;
    if (mounted && showSpinner) {
      setState(() {
        _isInitialLoading = true;
        _hasMore = true;
      });
    }

    try {
      final repo = _reportCtrl.studentRepository;
      final counts = await repo.getDakhilKharijCounts(
        schoolId: schoolId,
        query: _searchQuery,
        statusFilter: _statusFilter,
        classId: _selectedClassId,
      );
      final firstPage = await repo.getDakhilKharijPage(
        schoolId: schoolId,
        query: _searchQuery,
        statusFilter: _statusFilter,
        classId: _selectedClassId,
        limit: _pageSize,
        offset: 0,
      );
      final extChunk = await repo.getExtendedInfoMapForStudents(
        firstPage.map((s) => s.id).toList(),
      );

      if (!mounted || gen != _queryGeneration) return;
      setState(() {
        _totalCount = counts.total;
        _activeCount = counts.active;
        _slcCount = counts.slcIssued;
        _struckCount = counts.struckOff;
        _filteredCount = counts.filtered;
        _entries
          ..clear()
          ..addAll(firstPage);
        _extMap
          ..clear()
          ..addAll(extChunk);
        _hasMore = _entries.length < _filteredCount;
        _isInitialLoading = false;
      });
    } catch (_) {
      if (mounted && gen == _queryGeneration) {
        setState(() => _isInitialLoading = false);
      }
    }
  }

  Future<void> _loadNextPage() async {
    if (_isLoadingMore || _isInitialLoading || !_hasMore) return;
    final schoolId = _authCtrl.currentUser.value?.schoolId ?? '';
    if (schoolId.isEmpty) return;

    final gen = _queryGeneration;
    setState(() => _isLoadingMore = true);
    try {
      final repo = _reportCtrl.studentRepository;
      final nextPage = await repo.getDakhilKharijPage(
        schoolId: schoolId,
        query: _searchQuery,
        statusFilter: _statusFilter,
        classId: _selectedClassId,
        limit: _pageSize,
        offset: _entries.length,
      );
      final extChunk = await repo.getExtendedInfoMapForStudents(
        nextPage.map((s) => s.id).toList(),
      );
      if (!mounted || gen != _queryGeneration) return;
      setState(() {
        _entries.addAll(nextPage);
        _extMap.addAll(extChunk);
        _hasMore = _entries.length < _filteredCount && nextPage.isNotEmpty;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted && gen == _queryGeneration) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _exportPdf() async {
    final schoolId = _authCtrl.currentUser.value?.schoolId ?? '';
    if (schoolId.isEmpty || _filteredCount == 0) return;

    setState(() => _isExporting = true);
    try {
      final repo = _reportCtrl.studentRepository;
      // Fetch all matching records in ascending numeric Admission Number order for complete PDF
      final allMatching = await repo.getDakhilKharijPage(
        schoolId: schoolId,
        query: _searchQuery,
        statusFilter: _statusFilter,
        classId: _selectedClassId,
        limit: _filteredCount.clamp(1, 50000),
        offset: 0,
      );
      final allExt = await repo.getExtendedInfoMapForStudents(
        allMatching.map((s) => s.id).toList(),
      );
      final urduNameMap = <String, String>{};
      for (final s in allMatching) {
        final u = await StudentRepository.getStudentUrduName(s.id);
        if (u.isNotEmpty) urduNameMap[s.id] = u;
      }

      final bytes = await _buildDakhilKharijPdf(allMatching, allExt, urduNameMap);
      final code = (_school?.code ?? 'EMIS').replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
      final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      await PdfGeneratorService.shareOrPrintPdf(
        pdfBytes: bytes,
        filename: '${code}_Dakhil_Kharij_Register_$stamp.pdf',
      );
    } catch (e) {
      OneUiToast.show(
        'Could not generate Dakhil Kharij PDF: $e',
        title: 'Export Failed',
        type: OneUiToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<Uint8List> _buildDakhilKharijPdf(
    List<Student> entries,
    Map<String, StudentExtendedInfoModel> extMap,
    Map<String, String> urduNameMap,
  ) async {
    final assets = await PdfGeneratorService.preloadPdfAssets();
    final regularFont = assets.regularFontBytes.isNotEmpty
        ? pw.Font.ttf(assets.regularFontBytes.buffer.asByteData())
        : null;
    final boldFont = assets.boldFontBytes.isNotEmpty
        ? pw.Font.ttf(assets.boldFontBytes.buffer.asByteData())
        : regularFont;
    final urduFont = regularFont;

    final pdf = pw.Document(
      theme: regularFont != null
          ? pw.ThemeData.withFont(base: regularFont, bold: boldFont ?? regularFont)
          : null,
    );

    final schoolName = _school?.name ?? 'Government Primary School';
    final emisCode = _school?.code ?? '-';
    final printDate = DateFormat('dd MMM yyyy').format(DateTime.now());
    const borderSide = pw.BorderSide(color: PdfColors.grey400, width: 0.45);

    const headers = [
      'Adm #',
      'Adm Date',
      'Student Name (Eng / Urdu)',
      'Father Name & CNIC',
      'B-Form & Residence',
      'DOB (Figures & Words)',
      'Class',
      'Status',
      'Exit Date',
      'SLC #',
      'Reason / Remarks',
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      schoolName.toUpperCase(),
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                    ),
                    pw.Text(
                      'ADMISSION & WITHDRAWAL REGISTER (DAKHIL KHARIJ / AWR)  •  EMIS: $emisCode',
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Printed: $printDate', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(
                      'Total Entries: ${entries.length}  |  Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Divider(color: PdfColors.green900, thickness: 1.0, height: 1),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (ctx) => [
          pw.Table(
            border: const pw.TableBorder(
              top: borderSide,
              bottom: borderSide,
              left: borderSide,
              right: borderSide,
              horizontalInside: borderSide,
              verticalInside: borderSide,
            ),
            columnWidths: const {
              0: pw.FixedColumnWidth(42),
              1: pw.FixedColumnWidth(52),
              2: pw.FlexColumnWidth(2.0),
              3: pw.FlexColumnWidth(1.9),
              4: pw.FixedColumnWidth(72),
              5: pw.FixedColumnWidth(52),
              6: pw.FixedColumnWidth(46),
              7: pw.FixedColumnWidth(48),
              8: pw.FixedColumnWidth(52),
              9: pw.FixedColumnWidth(60),
              10: pw.FlexColumnWidth(2.3),
            },
            children: [
              pw.TableRow(
                repeat: true,
                decoration: const pw.BoxDecoration(color: PdfColors.green900),
                children: headers
                    .map(
                      (h) => pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 3.5, vertical: 4),
                        alignment: pw.Alignment.center,
                        child: pw.Text(
                          h,
                          style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...entries.map((s) {
                final ext = extMap[s.id];
                final cls = _classNameById[s.classId] ?? '-';
                final isStruck = s.status == 'inactive';
                final isReadmittedActive = s.status == 'active' && StudentRepository.isReadmittedEntry(ext);
                final statusStr = switch (s.status) {
                  'active' => isReadmittedActive ? 'Active (Re-admitted)' : 'Active',
                  'transferred' => 'SLC Issued',
                  'graduated' => 'Graduated',
                  'inactive' => 'Struck Off',
                  _ => s.status,
                };
                final parsedAdm = PdfGeneratorService.parseFlexibleDate(s.admissionDate);
                final admDateStr = parsedAdm != null
                    ? DateFormat('dd-MM-yyyy').format(parsedAdm)
                    : s.admissionDate;
                final parsedDob = PdfGeneratorService.parseFlexibleDate(s.dateOfBirth);
                final dobFig = parsedDob != null
                    ? DateFormat('dd-MM-yyyy').format(parsedDob)
                    : ((s.dateOfBirth ?? '').trim().isNotEmpty ? s.dateOfBirth! : '-');
                final dobWords = parsedDob != null ? PdfGeneratorService.dobToWords(parsedDob) : '';
                final bForm = (ext?.studentBForm ?? s.studentCnic ?? '').trim();
                final residence = (ext?.domicileDistrict ?? '').trim();
                final fatherCnicDigits =
                    (ext?.fatherCnic ?? s.fatherCnic ?? '').replaceAll(RegExp(r'[^0-9]'), '').split('');
                final urduName = (urduNameMap[s.id] ?? '').trim();
                final leavingDt = (ext?.leavingDate ?? '').trim();
                final slcNo = (ext?.slcNumber ?? '').trim();
                final reason = (ext?.leavingReason ?? '').trim();
                final textColor = isStruck ? PdfColors.red900 : PdfColors.black;

                pw.Widget miniCnicCube(String ch) => pw.Container(
                      width: 7.2,
                      height: 8.5,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey700, width: 0.4),
                      ),
                      child: pw.Text(
                        ch,
                        style: pw.TextStyle(fontSize: 5.2, fontWeight: pw.FontWeight.bold, color: textColor),
                      ),
                    );

                pw.Widget buildFatherCnicCubes() {
                  String d(int idx) => idx < fatherCnicDigits.length ? fatherCnicDigits[idx] : '';
                  return pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        for (int i = 0; i < 5; i++) miniCnicCube(d(i)),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                          child: pw.Text('-', style: pw.TextStyle(fontSize: 5.5, color: textColor)),
                        ),
                        for (int i = 5; i < 12; i++) miniCnicCube(d(i)),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                          child: pw.Text('-', style: pw.TextStyle(fontSize: 5.5, color: textColor)),
                        ),
                        miniCnicCube(d(12)),
                      ],
                    ),
                  );
                }

                pw.Widget cellBox(pw.Widget child, {bool left = false}) => pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 3.5, vertical: 3.5),
                      alignment: left ? pw.Alignment.centerLeft : pw.Alignment.center,
                      child: child,
                    );

                pw.Text cellTxt(String t, {bool bold = false, double size = 6.8}) => pw.Text(
                      t,
                      style: pw.TextStyle(
                        fontSize: size,
                        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                        color: textColor,
                      ),
                    );

                return pw.TableRow(
                  decoration: isStruck ? const pw.BoxDecoration(color: PdfColors.red50) : null,
                  children: [
                    cellBox(cellTxt(s.admissionNumber, bold: true)),
                    cellBox(cellTxt(admDateStr)),
                    cellBox(
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          cellTxt(s.fullName, bold: true),
                          if (urduName.isNotEmpty && urduFont != null)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(top: 1.5),
                              child: pw.Directionality(
                                textDirection: pw.TextDirection.rtl,
                                child: pw.Text(
                                  urduName,
                                  style: pw.TextStyle(font: urduFont, fontSize: 7.5, color: textColor),
                                ),
                              ),
                            ),
                        ],
                      ),
                      left: true,
                    ),
                    cellBox(
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          cellTxt(s.fatherOrGuardianName, bold: true),
                          pw.SizedBox(height: 2),
                          buildFatherCnicCubes(),
                        ],
                      ),
                      left: true,
                    ),
                    cellBox(
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          cellTxt(bForm.isEmpty ? '-' : bForm, size: 6.4),
                          if (residence.isNotEmpty)
                            cellTxt(residence, size: 6.0),
                        ],
                      ),
                      left: true,
                    ),
                    cellBox(
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          cellTxt(dobFig, bold: true, size: 6.6),
                          if (dobWords.isNotEmpty)
                            pw.Text(
                              dobWords,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: 5.3, color: textColor),
                            ),
                        ],
                      ),
                    ),
                    cellBox(cellTxt(cls)),
                    cellBox(cellTxt(statusStr, bold: isStruck)),
                    cellBox(cellTxt(leavingDt.isEmpty ? '-' : leavingDt)),
                    cellBox(cellTxt(slcNo.isEmpty ? '-' : slcNo)),
                    cellBox(cellTxt(reason.isEmpty ? '-' : reason), left: true),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 26),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              for (final label in const [
                'Signature of Incharge',
                'Signature of Inspection Committee',
                'Signature of Head Teacher',
              ])
                pw.Container(
                  width: 195,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        height: 18,
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: PdfColors.grey700, width: 0.7),
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        label,
                        style: pw.TextStyle(
                          fontSize: 8.0,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        backgroundColor: canvas,
        foregroundColor: headline,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dakhil Kharij Register',
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.35, color: headline),
            ),
            Text(
              '$_totalCount Total Entries',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: muted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Export Official PDF',
            onPressed: (_isExporting || _filteredCount == 0) ? null : _exportPdf,
            icon: _isExporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: surface, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Icon(Icons.picture_as_pdf_rounded, size: 19, color: headline),
                  ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // One UI 22px Borderless Squircle Search & Filter Card
          Container(
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              children: [
                SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    style: TextStyle(fontSize: 13, color: headline),
                    decoration: InputDecoration(
                      hintText: 'Search Adm #, student, father, Form-B...',
                      hintStyle: TextStyle(fontSize: 12, color: muted),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: muted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded, size: 16, color: muted),
                              onPressed: () {
                                _searchCtrl.clear();
                                _searchQuery = '';
                                _reloadFromStart();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: canvas,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (_classes.isNotEmpty) ...[
                              _buildClassFilterChip(),
                              const SizedBox(width: 6),
                            ],
                            _filterChip('all', 'All ($_totalCount)'),
                            const SizedBox(width: 6),
                            _filterChip('active', 'Active ($_activeCount)'),
                            const SizedBox(width: 6),
                            _filterChip('slc_issued', 'SLC ($_slcCount)'),
                            const SizedBox(width: 6),
                            _filterChip('inactive', 'Struck Off ($_struckCount)'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: border),

          // Subtle Pagination Status Strip
          if (!_isInitialLoading && _filteredCount > 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: canvas,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Showing ${_entries.length} of $_filteredCount',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted),
                  ),
                  Text(
                    'Ordered by Adm # ↑',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                  ),
                ],
              ),
            ),

          // Paginated Register List
          Expanded(
            child: _isInitialLoading
                ? const Center(child: CircularProgressIndicator())
                : _entries.isEmpty
                    ? AppEmptyState(
                        icon: Icons.menu_book_outlined,
                        badgeText: 'Dakhil Kharij',
                        title: 'No Register Entries Found',
                        message: _totalCount == 0
                            ? 'Students enrolled in your school will appear here permanently in ascending Admission Number order.'
                            : 'No entries match your current search or status filter.',
                        primaryActionLabel: _totalCount == 0 ? null : 'Reset Filters',
                        primaryActionIcon: Icons.restart_alt_rounded,
                        onPrimaryAction: _totalCount == 0
                            ? null
                            : () {
                                _searchCtrl.clear();
                                _searchQuery = '';
                                _statusFilter = 'all';
                                _selectedClassId = 'all';
                                _reloadFromStart();
                              },
                      )
                    : RefreshIndicator(
                        onRefresh: _handleRefresh,
                        child: ListView.separated(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                          itemCount: _entries.length + 1,
                          separatorBuilder: (_, _) => const SizedBox(height: 7),
                          itemBuilder: (ctx, i) {
                            if (i >= _entries.length) {
                              if (_hasMore) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(strokeWidth: 2.2),
                                          )
                                        : TextButton(
                                            onPressed: _loadNextPage,
                                            child: const Text('Load More'),
                                          ),
                                  ),
                                );
                              }
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: Text(
                                    'All $_filteredCount records loaded',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                                  ),
                                ),
                              );
                            }
                            final s = _entries[i];
                            final ext = _extMap[s.id];
                            final clsName = _classNameById[s.classId] ?? 'Class';
                            return _buildCleanEntryRow(s, ext, clsName, surface, border, headline, muted);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildCleanEntryRow(
    Student s,
    StudentExtendedInfoModel? ext,
    String clsName,
    Color surface,
    Color border,
    Color headline,
    Color muted,
  ) {
    final dark = AppTheme.isDark(context);
    final isActive = s.status == 'active';
    final isStruck = s.status == 'inactive';
    final isReadmittedActive = isActive && StudentRepository.isReadmittedEntry(ext);
    final statusColor = isActive
        ? (dark ? const Color(0xFF34D399) : const Color(0xFF16A34A))
        : (isStruck
            ? (dark ? const Color(0xFFFB7185) : const Color(0xFFDC2626))
            : (dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)));
    final statusLabel = isActive
        ? (isReadmittedActive ? 'Re-admitted' : 'Active')
        : (isStruck ? 'Struck Off' : (s.status == 'graduated' ? 'Graduated' : 'SLC'));

    final cardBg = isStruck
        ? (dark ? const Color(0xFF2A1519) : const Color(0xFFFEF2F2))
        : surface;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _showRecordDetailSheet(s, ext, clsName, statusLabel, statusColor),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 48),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isStruck
                      ? statusColor.withValues(alpha: dark ? 0.20 : 0.12)
                      : AppTheme.brandSoftBg(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '#${s.admissionNumber}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: isStruck ? statusColor : AppTheme.onBrandSoftBg(context),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: headline),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'S/O ${s.fatherOrGuardianName} • $clsName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: dark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: statusColor),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 18, color: muted.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRecordDetailSheet(
    Student s,
    StudentExtendedInfoModel? ext,
    String clsName,
    String statusLabel,
    Color statusColor,
  ) async {
    final isAdmin = Get.isRegistered<AuthController>() &&
        (Get.find<AuthController>().currentUser.value?.isAdmin ?? false);
    final parsedAdm = PdfGeneratorService.parseFlexibleDate(s.admissionDate);
    final admStr = parsedAdm != null ? DateFormat('dd-MM-yyyy').format(parsedAdm) : s.admissionDate;
    final parsedDob = PdfGeneratorService.parseFlexibleDate(s.dateOfBirth);
    final dobStr = parsedDob != null
        ? DateFormat('dd-MM-yyyy').format(parsedDob)
        : ((s.dateOfBirth ?? '').trim().isNotEmpty ? s.dateOfBirth! : 'Not set');
    final bForm = (ext?.studentBForm ?? s.studentCnic ?? '').trim();
    final fatherCnic = (ext?.fatherCnic ?? s.fatherCnic ?? '').trim();
    final residence = (ext?.domicileDistrict ?? '').trim();
    final leavingDt = (ext?.leavingDate ?? '').trim();
    final slcNo = (ext?.slcNumber ?? '').trim();
    final reason = (ext?.leavingReason ?? '').trim();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final canvas = AppTheme.canvas(ctx);
        final surface = AppTheme.surface(ctx);
        final headline = AppTheme.headline(ctx);
        final muted = AppTheme.muted(ctx);
        final brand = AppTheme.brand(ctx);

        Widget infoRow(String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value.isEmpty ? '—' : value,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: headline),
                    ),
                  ),
                ],
              ),
            );

        return Container(
          decoration: BoxDecoration(
            color: canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).padding.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.fullName,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: headline),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'S/O ${s.fatherOrGuardianName} • Adm #${s.admissionNumber}',
                          style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: statusColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    infoRow('Class', clsName),
                    Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                    infoRow('Admission Date', admStr),
                    Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                    infoRow('Date of Birth', dobStr),
                    if (fatherCnic.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('Father CNIC', fatherCnic),
                    ],
                    if (bForm.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('Student B-Form', bForm),
                    ],
                    if (residence.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('Residence', residence),
                    ],
                    if (leavingDt.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('Leaving Date', leavingDt),
                    ],
                    if (slcNo.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('SLC Number', slcNo),
                    ],
                    if (reason.isNotEmpty) ...[
                      Divider(height: 1, color: AppTheme.bentoBorder(ctx).withValues(alpha: 0.4)),
                      infoRow('Remarks', reason),
                    ],
                  ],
                ),
              ),
              if (isAdmin) ...[
                const SizedBox(height: 14),
                Builder(
                  builder: (_) {
                    final now = SubscriptionService.instance.effectiveNow;
                    final today = DateTime(now.year, now.month, now.day);
                    final struckDt = DateTime.tryParse(leavingDt);
                    final nextMonthFirst = struckDt != null
                        ? DateTime(struckDt.year, struckDt.month + 1, 1)
                        : null;
                    final isBlockedSameMonth = s.status == 'inactive' &&
                        nextMonthFirst != null &&
                        today.isBefore(nextMonthFirst);

                    return SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: isBlockedSameMonth
                              ? muted.withValues(alpha: 0.22)
                              : brand,
                          foregroundColor: isBlockedSameMonth ? muted : Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () async {
                          if (isBlockedSameMonth) {
                            final nextLabel = DateFormat('dd MMM yyyy').format(nextMonthFirst);
                            OneUiToast.show(
                              'Struck off this month. Re-admission is allowed starting from $nextLabel.',
                              title: 'Re-Admission Locked',
                              type: OneUiToastType.warning,
                            );
                            return;
                          }
                          Navigator.pop(ctx);
                          final changed = await Get.to<bool>(() => StudentStatusGovernanceView(student: s));
                          if (changed == true) {
                            await _reloadFromStart();
                          }
                        },
                        icon: Icon(
                          isBlockedSameMonth ? Icons.lock_clock_rounded : Icons.tune_rounded,
                          size: 19,
                        ),
                        label: Text(
                          isBlockedSameMonth
                              ? 'Re-Admit Available Next Month'
                              : s.status == 'active'
                                  ? 'Strike Off / Manage Status'
                                  : (s.status == 'inactive' ? 'Re-Admit / Status Record' : 'View Status Record'),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildClassFilterChip() {
    final isFiltered = _selectedClassId != 'all';
    final brand = AppTheme.brand(context);
    final label = isFiltered ? (_classNameById[_selectedClassId] ?? 'Class') : 'All Classes';

    return PopupMenuButton<String>(
      tooltip: 'Filter by Class',
      color: AppTheme.surface(context),
      onSelected: (val) {
        if (_selectedClassId == val) return;
        setState(() => _selectedClassId = val);
        _reloadFromStart();
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'all', child: Text('All Classes', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
        ..._classes.map(
          (c) => PopupMenuItem(
            value: c.id,
            child: Text(c.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: isFiltered ? brand : AppTheme.canvas(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isFiltered ? brand : AppTheme.bentoBorder(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isFiltered ? FontWeight.w800 : FontWeight.w600,
                color: isFiltered ? AppTheme.primaryCtaFg(context) : AppTheme.headline(context),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 16,
              color: isFiltered ? AppTheme.primaryCtaFg(context) : AppTheme.muted(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _statusFilter == key;
    final brand = AppTheme.brand(context);
    return GestureDetector(
      onTap: () {
        if (_statusFilter == key) return;
        setState(() => _statusFilter = key);
        _reloadFromStart();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? brand : AppTheme.canvas(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? brand : AppTheme.bentoBorder(context)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppTheme.primaryCtaFg(context) : AppTheme.headline(context),
          ),
        ),
      ),
    );
  }
}
