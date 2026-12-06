import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/cloud_storage_service.dart';
import '../../pdf_reports/pdf_generator_service.dart';
import '../students_controller.dart';

/// Professional Student Identity Card — ISO/IEC 7810 ID-1 (CR80) portrait.
///
/// Refined with official KP E&SED institutional identity:
/// Deep Navy Blue base (`#0F2942`) with elegant Emerald Green & Gold wave accents,
/// clean geometric typography, high-contrast crisp readability.
class StudentIdCardView extends StatefulWidget {
  final Student student;
  final String schoolName;
  final String className;
  final String sectionName;

  const StudentIdCardView({
    super.key,
    required this.student,
    required this.schoolName,
    required this.className,
    required this.sectionName,
  });

  @override
  State<StudentIdCardView> createState() => _StudentIdCardViewState();
}

// ─── Geometry (points) ────────────────────────────────────────────────────
const double _kW = 54.0 * PdfPageFormat.mm; // 153.07
const double _kH = 85.6 * PdfPageFormat.mm; // 242.65
const double _kRadius = 3.18 * PdfPageFormat.mm; // CR80 corner radius
const double _kPhoto = 68;
const double _kRowH = 10;
const double _kRowGap = 1.6;
const double _kQrBox = 44;

// ─── Darker Blue & Yellow Institutional Palette ────────────────────────────
const int _cBg = 0xFF0B3B66; // Deep Royal Blue Base
const int _cBgSoft = 0xFF12548E; // Slightly Lighter Blue Soft Wave
const int _cWave = 0xFF198754; // Official KP E&SED Green Accent Wave
const int _cGold = 0xFFFACC15; // Crisp Yellow Border / Accent
const int _cPanel = 0xFFF8FAFC; // Crisp White-Slate ID Panel
const int _cRow = 0xFFDBEAFE; // Soft Blue Info Row
const int _cMint = 0xFFBFDBFE; // Light Blue Text on Header/Footer
const int _cInk = 0xFF0F172A; // Deep Ink Slate (Crisp Text)
const int _cBrandText = 0xFF0F5132; // KP E&SED Green for Candidate Name & Keys

/// Vector shapes shared by screen + PDF.  Ops: ['M',x,y] ['L',x,y] ['C',x1,y1,x2,y2,x,y]
class _Shape {
  final int color;
  final List<List<Object>> ops;
  const _Shape(this.color, this.ops);
}

const double _w = _kW;
final List<_Shape> _shapes = [
  // Soft decorative navy blobs on the dark background
  const _Shape(_cBgSoft, [
    ['M', 0.0, 0.0], ['L', 52.0, 0.0], ['C', 40.0, 18.0, 18.0, 30.0, 0.0, 34.0], ['L', 0.0, 0.0],
  ]),
  const _Shape(_cBgSoft, [
    ['M', _w, 200.0], ['C', 130.0, 215.0, 120.0, 232.0, 118.0, 242.65], ['L', _w, 242.65], ['L', _w, 200.0],
  ]),
  // Upper emerald wave (sits just above the panel)
  const _Shape(_cWave, [
    ['M', 0.0, 60.0], ['C', 42.0, 40.0, 100.0, 82.0, _w, 50.0],
    ['L', _w, 60.0], ['C', 100.0, 92.0, 42.0, 50.0, 0.0, 70.0], ['L', 0.0, 60.0],
  ]),
  // Thin gold line on the upper edge
  const _Shape(_cGold, [
    ['M', 0.0, 69.0], ['C', 42.0, 49.0, 100.0, 91.0, _w, 59.0],
    ['L', _w, 61.0], ['C', 100.0, 93.0, 42.0, 51.0, 0.0, 71.0], ['L', 0.0, 69.0],
  ]),
  // Main light panel
  const _Shape(_cPanel, [
    ['M', 0.0, 71.0], ['C', 42.0, 51.0, 100.0, 93.0, _w, 61.0],
    ['L', _w, 168.0], ['C', 112.0, 184.0, 48.0, 156.0, 0.0, 176.0], ['L', 0.0, 71.0],
  ]),
  // Lower accent wave
  const _Shape(_cWave, [
    ['M', 0.0, 176.0], ['C', 48.0, 156.0, 112.0, 184.0, _w, 168.0],
    ['L', _w, 176.0], ['C', 112.0, 192.0, 48.0, 164.0, 0.0, 184.0], ['L', 0.0, 176.0],
  ]),
];

class _WavePainter extends CustomPainter {
  final double s;
  _WavePainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    for (final sh in _shapes) {
      final p = Path();
      for (final op in sh.ops) {
        final v = op.sublist(1).map((e) => (e as double) * s).toList();
        switch (op[0]) {
          case 'M':
            p.moveTo(v[0], v[1]);
          case 'L':
            p.lineTo(v[0], v[1]);
          case 'C':
            p.cubicTo(v[0], v[1], v[2], v[3], v[4], v[5]);
        }
      }
      p.close();
      canvas.drawPath(p, Paint()..color = Color(sh.color)..isAntiAlias = true);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.s != s;
}

void _pdfWaves(PdfGraphics g, PdfPoint size) {
  final h = size.y; // PDF origin is bottom-left → flip Y
  for (final sh in _shapes) {
    g.setFillColor(PdfColor.fromInt(sh.color));
    for (final op in sh.ops) {
      final v = op.sublist(1).map((e) => e as double).toList();
      switch (op[0]) {
        case 'M':
          g.moveTo(v[0], h - v[1]);
        case 'L':
          g.lineTo(v[0], h - v[1]);
        case 'C':
          g.curveTo(v[0], h - v[1], v[2], h - v[3], v[4], h - v[5]);
      }
    }
    g.closePath();
    g.fillPath();
  }
}

class _StudentIdCardViewState extends State<StudentIdCardView> {
  late Student _currentStudent;
  School? _school;
  Uint8List? _photoBytes;

  @override
  void initState() {
    super.initState();
    _currentStudent = widget.student;
    _loadSchool();
    _loadPhoto();
  }

  Future<void> _loadSchool() async {
    try {
      final repo = Get.find<StudentsController>().studentRepository;
      final sch = await repo.getSchool(_currentStudent.schoolId);
      if (mounted) setState(() => _school = sch);
    } catch (_) {}
  }

  Future<void> _loadPhoto() async {
    final url = _currentStudent.photoUrl;
    if (url == null || url.trim().isEmpty) return;
    try {
      final resolved = CloudStorageService.resolveUrlOrPath(url);
      File? f;
      if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
        f = await CloudStorageService.instance.getCachedFileForRemoteUrl(resolved);
      } else {
        f = File(resolved);
      }
      if (f != null && await f.exists()) {
        final bytes = await f.readAsBytes();
        if (mounted) setState(() => _photoBytes = bytes);
      }
    } catch (_) {}
  }

  // ─── Data ───────────────────────────────────────────────────────────────
  String get _schoolName {
    final n = _school?.name.trim() ?? '';
    if (n.isNotEmpty) return n.toUpperCase();
    final w = widget.schoolName.trim();
    return (w.isNotEmpty ? w : 'Government Primary School').toUpperCase();
  }

  String get _emis => _school?.code.trim() ?? '';

  String get _session {
    final s = _school?.academicYearStart ?? '';
    final e = _school?.academicYearEnd ?? '';
    if (s.length >= 4 && e.length >= 4 && s.substring(0, 4) != e.substring(0, 4)) {
      return '${s.substring(0, 4)}-${e.substring(0, 4)}';
    }
    final now = DateTime.now();
    final y = now.month >= 4 ? now.year : now.year - 1; // KPK session starts in April
    return '$y-${y + 1}';
  }

  String get _initial {
    final n = _currentStudent.fullName.trim();
    return n.isNotEmpty ? n.substring(0, 1).toUpperCase() : 'S';
  }

  List<MapEntry<String, String>> get _rows => [
        MapEntry(
          _currentStudent.gender.toLowerCase() == 'female' ? 'D/O' : 'S/O',
          _currentStudent.fatherOrGuardianName.toUpperCase(),
        ),
        MapEntry('CLASS', widget.className.toUpperCase()),
        MapEntry('ROLL NO', _currentStudent.rollNumber ?? '-'),
        MapEntry('ADMISSION NO', _currentStudent.admissionNumber),
      ];

  // ─── PRINT ──────────────────────────────────────────────────────────────
  Future<void> _printIdCardPdf() async {
    final assets = await PdfGeneratorService.preloadPdfAssets();
    final regular =
        assets.regularFontBytes.isNotEmpty ? pw.Font.ttf(assets.regularFontBytes.buffer.asByteData()) : null;
    final bold = assets.boldFontBytes.isNotEmpty ? pw.Font.ttf(assets.boldFontBytes.buffer.asByteData()) : null;
    final logo = (assets.kpkGovtLogoBytes?.isNotEmpty ?? false) ? pw.MemoryImage(assets.kpkGovtLogoBytes!) : null;
    final photo = (_photoBytes?.isNotEmpty ?? false) ? pw.MemoryImage(_photoBytes!) : null;

    pw.TextStyle t(double size, {bool b = false, int color = _cInk, double ls = 0}) => pw.TextStyle(
          font: b ? bold : regular,
          fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontSize: size,
          color: PdfColor.fromInt(color),
          letterSpacing: ls,
        );

    final doc = pw.Document(title: 'Student ID Card - ${_currentStudent.fullName}');
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(_kW, _kH, marginAll: 0),
        build: (_) => pw.Container(
          width: _kW,
          height: _kH,
          color: const PdfColor.fromInt(_cBg),
          child: pw.Stack(
            children: [
              pw.CustomPaint(size: const PdfPoint(_kW, _kH), painter: _pdfWaves),
              pw.Column(
                children: [
                  pw.SizedBox(height: 8),
                  // School header
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 9),
                    child: pw.Row(
                      children: [
                        pw.Container(
                          width: 18,
                          height: 18,
                          padding: const pw.EdgeInsets.all(1),
                          decoration: const pw.BoxDecoration(color: PdfColors.white, shape: pw.BoxShape.circle),
                          child: logo != null ? pw.ClipOval(child: pw.Image(logo, fit: pw.BoxFit.cover)) : pw.SizedBox(),
                        ),
                        pw.SizedBox(width: 4),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(_schoolName, style: t(5.4, b: true, color: 0xFFFFFFFF, ls: 0.2), maxLines: 2),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                _emis.isNotEmpty ? 'EMIS CODE: $_emis' : 'STUDENT IDENTITY CARD',
                                style: t(3.6, color: _cMint, ls: 0.3),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  // Photo with gold ring
                  pw.Container(
                    width: _kPhoto,
                    height: _kPhoto,
                    padding: const pw.EdgeInsets.all(1.6),
                    decoration: const pw.BoxDecoration(color: PdfColor.fromInt(_cGold), shape: pw.BoxShape.circle),
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(1.4),
                      decoration: const pw.BoxDecoration(color: PdfColors.white, shape: pw.BoxShape.circle),
                      child: pw.ClipOval(
                        child: photo != null
                            ? pw.Image(photo, fit: pw.BoxFit.cover)
                            : pw.Container(
                                color: const PdfColor.fromInt(_cRow),
                                alignment: pw.Alignment.center,
                                child: pw.Text(_initial, style: t(19, b: true, color: _cBrandText)),
                              ),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  // Name
                  pw.Container(
                    height: 12,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                    alignment: pw.Alignment.center,
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: pw.Text(
                        _currentStudent.fullName.toUpperCase(),
                        style: t(8.8, b: true, color: _cBrandText, ls: 0.3),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  // Info rows
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10),
                    child: pw.Column(
                      children: _rows
                          .map((r) => pw.Container(
                                height: _kRowH,
                                margin: const pw.EdgeInsets.only(bottom: _kRowGap),
                                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                                decoration: const pw.BoxDecoration(
                                  color: PdfColor.fromInt(_cRow),
                                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(2.5)),
                                ),
                                child: pw.Row(
                                  children: [
                                    pw.Text(r.key, style: t(4.2, b: true, color: _cBrandText, ls: 0.2)),
                                    pw.SizedBox(width: 4),
                                    pw.Expanded(
                                      child: pw.Text(
                                        r.value,
                                        style: t(4.8, b: true, color: _cInk),
                                        textAlign: pw.TextAlign.right,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                  pw.Spacer(),
                  // Bottom: session | QR | signature
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 9),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('SESSION', style: t(3.6, color: _cMint, ls: 0.4)),
                              pw.SizedBox(height: 1),
                              pw.Text(_session, style: t(5.4, b: true, color: 0xFFFFFFFF)),
                            ],
                          ),
                        ),
                        pw.Container(
                          width: _kQrBox,
                          height: _kQrBox,
                          padding: const pw.EdgeInsets.all(2.5),
                          decoration: const pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.all(pw.Radius.circular(3)),
                          ),
                          child: pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
                            data: _currentStudent.qrToken,
                            color: const PdfColor.fromInt(_cInk),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Container(width: 30, height: 0.5, color: PdfColors.white),
                              pw.SizedBox(height: 1.5),
                              pw.Text('HEAD TEACHER', style: t(3.6, color: _cMint, ls: 0.4)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 8),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'Student_ID_${_currentStudent.admissionNumber}.pdf'.replaceAll(' ', '_'),
    );
  }

  // ─── SCREEN PREVIEW (same layout × s) ───────────────────────────────────
  Widget _buildCard(double s) {
    TextStyle t(double size, {bool b = false, int color = _cInk, double ls = 0}) => TextStyle(
          fontSize: size * s,
          fontWeight: b ? FontWeight.w800 : FontWeight.w500,
          color: Color(color),
          letterSpacing: ls * s,
          height: 1.15,
        );

    return Container(
      width: _kW * s,
      height: _kH * s,
      decoration: BoxDecoration(
        color: const Color(_cBg),
        borderRadius: BorderRadius.circular(_kRadius * s),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 28, offset: const Offset(0, 12)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kRadius * s),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _WavePainter(s))),
            Column(
              children: [
                SizedBox(height: 8 * s),
                // School header
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 9 * s),
                  child: Row(
                    children: [
                      Container(
                        width: 18 * s,
                        height: 18 * s,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Icon(Icons.school_rounded, size: 12 * s, color: const Color(_cBg)),
                      ),
                      SizedBox(width: 4 * s),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _schoolName,
                              style: t(5.4, b: true, color: 0xFFFFFFFF, ls: 0.2),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 1 * s),
                            Text(
                              _emis.isNotEmpty ? 'EMIS CODE: $_emis' : 'STUDENT IDENTITY CARD',
                              style: t(3.6, color: _cMint, ls: 0.3),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 6 * s),
                // Photo with gold ring
                Container(
                  width: _kPhoto * s,
                  height: _kPhoto * s,
                  padding: EdgeInsets.all(1.6 * s),
                  decoration: const BoxDecoration(color: Color(_cGold), shape: BoxShape.circle),
                  child: Container(
                    padding: EdgeInsets.all(1.4 * s),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: ClipOval(
                      child: _photoBytes != null
                          ? Image.memory(_photoBytes!, fit: BoxFit.cover)
                          : Container(
                              color: const Color(_cRow),
                              alignment: Alignment.center,
                              child: Text(_initial, style: t(19, b: true, color: _cBrandText)),
                            ),
                    ),
                  ),
                ),
                SizedBox(height: 4 * s),
                // Name
                Container(
                  height: 12 * s,
                  padding: EdgeInsets.symmetric(horizontal: 8 * s),
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _currentStudent.fullName.toUpperCase(),
                      style: t(8.8, b: true, color: _cBrandText, ls: 0.3),
                    ),
                  ),
                ),
                SizedBox(height: 3 * s),
                // Info rows
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10 * s),
                  child: Column(
                    children: _rows
                        .map((r) => Container(
                              height: _kRowH * s,
                              margin: EdgeInsets.only(bottom: _kRowGap * s),
                              padding: EdgeInsets.symmetric(horizontal: 4 * s),
                              decoration: BoxDecoration(
                                color: const Color(_cRow),
                                borderRadius: BorderRadius.circular(2.5 * s),
                              ),
                              child: Row(
                                children: [
                                  Text(r.key, style: t(4.2, b: true, color: _cBrandText, ls: 0.2)),
                                  SizedBox(width: 4 * s),
                                  Expanded(
                                    child: Text(
                                      r.value,
                                      style: t(4.8, b: true, color: _cInk),
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ))
                        .toList(),
                  ),
                ),
                const Spacer(),
                // Bottom: session | QR | signature
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 9 * s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('SESSION', style: t(3.6, color: _cMint, ls: 0.4)),
                            SizedBox(height: 1 * s),
                            Text(_session, style: t(5.4, b: true, color: 0xFFFFFFFF)),
                          ],
                        ),
                      ),
                      Container(
                        width: _kQrBox * s,
                        height: _kQrBox * s,
                        padding: EdgeInsets.all(2.5 * s),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(3 * s),
                        ),
                        child: QrImageView(
                          data: _currentStudent.qrToken,
                          version: QrVersions.auto,
                          padding: EdgeInsets.zero,
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(_cInk)),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(_cInk),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(width: 30 * s, height: 0.5 * s, color: Colors.white),
                            SizedBox(height: 1.5 * s),
                            Text('HEAD TEACHER', style: t(3.6, color: _cMint, ls: 0.4)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8 * s),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmRotateQr(BuildContext context) {
    final studentsCtrl = Get.find<StudentsController>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.security_update_warning_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Expanded(child: Text('Rotate & Revoke QR Code?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: Text(
          'This will generate a new QR credential for ${_currentStudent.fullName} and permanently revoke the previous card.\n\nIf someone scans the old card, the gate scanner will reject it.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade800, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final updated = await studentsCtrl.rotateQrCode(_currentStudent);
              if (updated != null && mounted) {
                setState(() => _currentStudent = updated);
              }
            },
            child: const Text('Rotate QR & Revoke Old'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final previewW = (screenW - 48).clamp(220.0, 320.0);
    final s = previewW / _kW;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text(
          'Student QR ID Card',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF0F172A)),
            ),
            tooltip: 'Rotate / Replace Lost QR Code',
            onPressed: () => _confirmRotateQr(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCard(s),
              const SizedBox(height: 12),
              const Text(
                'CR80 Standard  •  54 × 85.6 mm  •  KPESED Official Card',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: previewW,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(_cBg),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.print_rounded, size: 20),
                  label: const Text('PRINT ID CARD', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _printIdCardPdf,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: previewW,
                height: 42,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.amber.shade900,
                    side: BorderSide(color: Colors.amber.shade800),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.key_off_rounded, size: 17),
                  label: const Text('REPLACE LOST CARD QR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  onPressed: () => _confirmRotateQr(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
