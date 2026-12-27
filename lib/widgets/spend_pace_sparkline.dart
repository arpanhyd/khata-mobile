// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Lightweight 120Hz CustomPainter sparkline showing cumulative monthly spend
/// against the ideal linear budget pace. Zero third-party chart dependencies.
class SpendPaceSparkline extends StatelessWidget {
  const SpendPaceSparkline({
    super.key,
    required this.dailyCumulativePaise,
    required this.budgetPaise,
    required this.totalDaysInMonth,
    this.height = 54,
    this.accentColor,
    this.showLegend = true,
  });

  /// Cumulative spend (integer paise) from day 1 through today (IST).
  final List<int> dailyCumulativePaise;

  /// Target monthly budget (integer paise).
  final int budgetPaise;

  /// Calendar days in the current IST month (28..31).
  final int totalDaysInMonth;

  final double height;
  final Color? accentColor;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final lineColor = accentColor ?? kc.primary;
    final totalDays = math.max(1, totalDaysInMonth);
    final currentDay = dailyCumulativePaise.isEmpty
        ? 1
        : dailyCumulativePaise.length.clamp(1, totalDays);
    final latestSpend =
        dailyCumulativePaise.isEmpty ? 0 : dailyCumulativePaise.last;
    final idealToday =
        budgetPaise > 0 ? (budgetPaise * currentDay) ~/ totalDays : 0;
    final isUnderPace = budgetPaise > 0 && latestSpend <= idealToday;

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _SpendPacePainter(
                series: dailyCumulativePaise,
                budgetPaise: budgetPaise,
                totalDays: totalDays,
                lineColor: lineColor,
                guideColor: kc.inkSubtle.withValues(alpha: 0.42),
                baselineColor: kc.divider,
              ),
            ),
          ),
          if (showLegend) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'DAY 1',
                  style: KhataType.mono(
                    fontSize: 9.5,
                    color: kc.inkSubtle,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: lineColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    budgetPaise <= 0
                        ? 'NO BUDGET SET'
                        : isUnderPace
                            ? 'PACE: BELOW IDEAL'
                            : 'PACE: ABOVE IDEAL',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KhataType.mono(
                      fontSize: 9.5,
                      color: isUnderPace ? kc.inkMuted : lineColor,
                      weight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'DAY $totalDays',
                  style: KhataType.mono(
                    fontSize: 9.5,
                    color: kc.inkSubtle,
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SpendPacePainter extends CustomPainter {
  const _SpendPacePainter({
    required this.series,
    required this.budgetPaise,
    required this.totalDays,
    required this.lineColor,
    required this.guideColor,
    required this.baselineColor,
  });

  final List<int> series;
  final int budgetPaise;
  final int totalDays;
  final Color lineColor;
  final Color guideColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;

    const topPad = 6.0;
    const bottomPad = 4.0;
    final chartH = size.height - topPad - bottomPad;
    final chartW = size.width;
    final denomDays = math.max(1, totalDays - 1);

    final maxVal = math.max(
      1,
      math.max(
        budgetPaise,
        series.isEmpty ? 0 : series.last,
      ),
    );

    double xForDayIndex(int idx) =>
        (idx / denomDays).clamp(0.0, 1.0) * chartW;
    double yForPaise(int paise) =>
        topPad + chartH * (1.0 - (paise / maxVal).clamp(0.0, 1.0));

    // Hairline baseline
    final basePaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, topPad + chartH),
      Offset(chartW, topPad + chartH),
      basePaint,
    );

    // Subtle dashed ideal linear pace line (0 -> budgetPaise)
    if (budgetPaise > 0) {
      final start = Offset(0, yForPaise(0));
      final end = Offset(chartW, yForPaise(budgetPaise));
      final guidePaint = Paint()
        ..color = guideColor
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      _drawDashedLine(canvas, start, end, guidePaint, dash: 4, gap: 4);
    }

    if (series.isEmpty) return;

    final points = <Offset>[
      for (var i = 0; i < series.length; i++)
        Offset(xForDayIndex(i), yForPaise(series[i])),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      path.lineTo(points.first.dx + 0.5, points.first.dy);
    } else {
      for (var i = 0; i < points.length - 1; i++) {
        final p0 = points[i];
        final p1 = points[i + 1];
        final midX = (p0.dx + p1.dx) * 0.5;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
    }

    // Soft vertical gradient fill under spend curve
    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, topPad + chartH)
      ..lineTo(points.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.24),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, chartW, chartH));
    canvas.drawPath(fillPath, fillPaint);

    // Crisp spend curve stroke
    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    // Active dot with subtle halo on today's point
    final last = points.last;
    canvas.drawCircle(
      last,
      7.0,
      Paint()..color = lineColor.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      last,
      3.5,
      Paint()..color = lineColor,
    );
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    if (distance <= 0) return;
    final ux = dx / distance;
    final uy = dy / distance;
    var traveled = 0.0;
    while (traveled < distance) {
      final segEnd = math.min(traveled + dash, distance);
      canvas.drawLine(
        Offset(start.dx + ux * traveled, start.dy + uy * traveled),
        Offset(start.dx + ux * segEnd, start.dy + uy * segEnd),
        paint,
      );
      traveled += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _SpendPacePainter oldDelegate) {
    if (oldDelegate.budgetPaise != budgetPaise ||
        oldDelegate.totalDays != totalDays ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.guideColor != guideColor ||
        oldDelegate.baselineColor != baselineColor ||
        oldDelegate.series.length != series.length) {
      return true;
    }
    for (var i = 0; i < series.length; i++) {
      if (oldDelegate.series[i] != series[i]) return true;
    }
    return false;
  }
}
