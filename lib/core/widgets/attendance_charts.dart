import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../theme/app_theme.dart';
import '../../modules/home/views/main_navigation_shell.dart';

class ChartSegment {
  final double value;
  final Color color;
  final String label;

  const ChartSegment({
    required this.value,
    required this.color,
    required this.label,
  });
}

/// Executive Animated Circular Percentage Donut Chart for the Home Dashboard.
/// Features:
/// - Smooth 1400ms progressive arc sweep & tabular percentage count-up
/// - Soft colored glow halo & leading-edge white cap indicator dot
/// - Subtle continuous breathing pulse glow on the active progress arc
/// - Automatic replay when switching back to the Home tab, changing class, or tapping the chart
class AnimatedAttendanceDonutChart extends StatefulWidget {
  final int present;
  final int absent;
  final int lateCount;
  final int leave;
  final int halfDay;
  final int unmarked;
  final double size;
  final double strokeWidth;

  const AnimatedAttendanceDonutChart({
    super.key,
    required this.present,
    required this.absent,
    required this.lateCount,
    required this.leave,
    required this.halfDay,
    required this.unmarked,
    this.size = 108,
    this.strokeWidth = 12,
  });

  int get total => present + absent + lateCount + leave + halfDay + unmarked;

  double get attendancePercentage {
    if (total == 0) return 0;
    return ((present + lateCount + (halfDay * 0.5)) / total * 100).clamp(0.0, 100.0);
  }

  @override
  State<AnimatedAttendanceDonutChart> createState() => _AnimatedAttendanceDonutChartState();
}

class _AnimatedAttendanceDonutChartState extends State<AnimatedAttendanceDonutChart>
    with TickerProviderStateMixin {
  late final AnimationController _sweepController;
  late final Animation<double> _sweepAnimation;
  late final Animation<double> _scaleAnimation;

  late final AnimationController _pulseController;
  Worker? _tabWorker;

  @override
  void initState() {
    super.initState();

    // Primary sweep & count-up animation (1400ms smooth quartic curve)
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _sweepAnimation = CurvedAnimation(
      parent: _sweepController,
      curve: Curves.easeOutQuart,
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.88, end: 1.04).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 75,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.04, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_sweepController);

    // Subtle continuous breathing glow on the active arc
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    // Start sweep right after the first frame so the user always sees the entrance animation
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _sweepController.forward(from: 0.0);
      }
    });

    // Replay sweep animation whenever the user switches back to the Home tab (index 0)
    if (Get.isRegistered<MainNavigationController>()) {
      final navCtrl = Get.find<MainNavigationController>();
      _tabWorker = ever<int>(navCtrl.selectedIndex, (idx) {
        if (idx == 0 && mounted) {
          _sweepController.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedAttendanceDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.present != widget.present ||
        oldWidget.absent != widget.absent ||
        oldWidget.lateCount != widget.lateCount ||
        oldWidget.leave != widget.leave ||
        oldWidget.halfDay != widget.halfDay ||
        oldWidget.unmarked != widget.unmarked) {
      _sweepController.forward(from: 0.0);
    }
  }

  void _replayAnimation() {
    HapticFeedback.selectionClick();
    _sweepController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
    _sweepController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final total = widget.total;
    final pct = widget.attendancePercentage;

    // Refined Samsung One UI semantic ring palette (high clarity in light & dark mode)
    final cPresent = isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A);
    final cLate = isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
    final cHalfDay = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final cLeave = isDark ? const Color(0xFF818CF8) : const Color(0xFF6366F1);
    final cAbsent = isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
    final cleanTrack = isDark ? const Color(0xFF1E2A3D) : const Color(0xFFE9EFF6);

    final segments = <ChartSegment>[
      if (widget.present > 0)
        ChartSegment(value: widget.present.toDouble(), color: cPresent, label: 'Present'),
      if (widget.lateCount > 0)
        ChartSegment(value: widget.lateCount.toDouble(), color: cLate, label: 'Late'),
      if (widget.halfDay > 0)
        ChartSegment(value: widget.halfDay.toDouble(), color: cHalfDay, label: 'Half-Day'),
      if (widget.leave > 0)
        ChartSegment(value: widget.leave.toDouble(), color: cLeave, label: 'Leave'),
      if (widget.absent > 0)
        ChartSegment(value: widget.absent.toDouble(), color: cAbsent, label: 'Absent'),
      if (widget.unmarked > 0)
        ChartSegment(value: widget.unmarked.toDouble(), color: cleanTrack, label: 'Unmarked'),
    ];

    return GestureDetector(
      onTap: _replayAnimation,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_sweepController, _pulseController]),
        builder: (context, _) {
          final progress = _sweepAnimation.value;
          final pulse = _pulseController.value;
          final scale = _scaleAnimation.value;

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Crisp Samsung One UI Multi-Segment Ring
                CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: _DonutChartPainter(
                    segments: segments,
                    total: total.toDouble(),
                    progress: progress,
                    pulse: pulse,
                    strokeWidth: widget.strokeWidth,
                    trackColor: cleanTrack,
                  ),
                ),

                // Center Percentage Counter
                Transform.scale(
                  scale: scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${(pct * progress).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: widget.size * 0.235,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.headline(context),
                          height: 1.05,
                          letterSpacing: -0.7,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Present',
                        style: TextStyle(
                          fontSize: widget.size * 0.10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                          color: AppTheme.muted(context),
                        ),
                      ),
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

class _DonutChartPainter extends CustomPainter {
  final List<ChartSegment> segments;
  final double total;
  final double progress;
  final double pulse;
  final double strokeWidth;
  final Color trackColor;

  _DonutChartPainter({
    required this.segments,
    required this.total,
    required this.progress,
    required this.pulse,
    required this.strokeWidth,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. Clean Background Track Ring
    final bgPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, bgPaint);

    if (total <= 0 || segments.isEmpty || progress <= 0.001) return;

    double startAngle = -math.pi / 2;
    final coloredSegments = segments.where((s) => s.label != 'Unmarked').toList();
    final gapAngle = coloredSegments.length > 1 ? 0.065 : 0.0;
    double? primaryTipAngle;

    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      if (seg.label == 'Unmarked') {
        startAngle += (seg.value / total) * 2 * math.pi * progress;
        continue;
      }
      final fullSegmentAngle = (seg.value / total) * 2 * math.pi * progress;
      final sweepAngle = fullSegmentAngle - gapAngle;

      if (sweepAngle > 0) {
        final arcStart = startAngle + (gapAngle / 2);

        // 2. Crisp Foreground Segment Arc (One UI flat precision, no muddy blur)
        final segPaint = Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = coloredSegments.length == 1 && fullSegmentAngle >= (2 * math.pi - 0.02)
              ? StrokeCap.butt
              : StrokeCap.round;

        canvas.drawArc(rect, arcStart, sweepAngle, false, segPaint);

        if (i == 0 && sweepAngle > 0.14) {
          primaryTipAngle = arcStart + sweepAngle;
        }
      }
      startAngle += fullSegmentAngle;
    }

    // 3. Subtle Leading-Edge Indicator Dot on Primary Arc
    if (primaryTipAngle != null) {
      final tipOffset = Offset(
        center.dx + radius * math.cos(primaryTipAngle),
        center.dy + radius * math.sin(primaryTipAngle),
      );
      final dotPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(tipOffset, (strokeWidth * 0.24).clamp(1.8, 3.2), dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulse != pulse ||
        oldDelegate.total != total ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.segments.length != segments.length;
  }
}

/// Horizontal stacked bar chart for monthly breakdown
class AttendanceStackedBar extends StatelessWidget {
  final int present;
  final int lateCount;
  final int halfDay;
  final int leave;
  final int absent;
  final double height;

  const AttendanceStackedBar({
    super.key,
    required this.present,
    required this.lateCount,
    this.halfDay = 0,
    required this.leave,
    required this.absent,
    this.height = 10,
  });

  int get total => present + lateCount + halfDay + leave + absent;

  @override
  Widget build(BuildContext context) {
    if (total == 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.bentoBorder(context),
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (present > 0)
              Expanded(
                flex: present,
                child: Container(color: AppColors.present),
              ),
            if (lateCount > 0)
              Expanded(
                flex: lateCount,
                child: Container(color: AppColors.late),
              ),
            if (halfDay > 0)
              Expanded(
                flex: halfDay,
                child: Container(color: AppColors.halfDay),
              ),
            if (leave > 0)
              Expanded(
                flex: leave,
                child: Container(color: AppColors.leave),
              ),
            if (absent > 0)
              Expanded(
                flex: absent,
                child: Container(color: AppColors.absent),
              ),
          ],
        ),
      ),
    );
  }
}
