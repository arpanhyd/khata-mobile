// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Animated circular budget progress ring that shifts from primary emerald
/// to warm saffron (>=80%) to coral red (>=100%). Wrapped in a [RepaintBoundary].
class BudgetRing extends StatelessWidget {
  const BudgetRing({
    super.key,
    required this.percent,
    this.size = 86,
    this.strokeWidth = 8,
  });

  final int percent;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final clampedFraction = (percent / 100).clamp(0.0, 1.0);
    final color = percent >= 100
        ? kc.danger
        : percent >= 80
            ? kc.warm
            : kc.primary;

    return RepaintBoundary(
      child: Semantics(
        label: '$percent percent of budget used',
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clampedFraction),
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) {
              return CustomPaint(
                painter: _RingPainter(
                  progress: progress,
                  trackColor: kc.ringTrack,
                  progressColor: color,
                  strokeWidth: strokeWidth,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$percent%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: kc.ink,
                          height: 1.0,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'USED',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: kc.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0.001) {
      final fgPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress ||
      old.progressColor != progressColor ||
      old.trackColor != trackColor;
}
