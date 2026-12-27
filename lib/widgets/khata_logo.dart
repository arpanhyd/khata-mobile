// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Luxury matte-obsidian & brushed-champagne seal emblem featuring an
/// interlocking hollow-ribbon geometric Indian Rupee (₹) mark.
///
/// Supports optional vector stroke draw-in via [drawProgress] (0.0..1.0)
/// for the startup sequence and a slow diagonal metallic sheen sweep via
/// [showShimmer].
class KhataLogo extends StatefulWidget {
  const KhataLogo({
    super.key,
    this.size = 88,
    this.showShimmer = false,
    this.showShadow = true,
    this.drawProgress = 1.0,
  });

  final double size;
  final bool showShimmer;
  final bool showShadow;

  /// Controls vector trace-in progress (0.0 = hidden, 1.0 = fully rendered).
  final double drawProgress;

  @override
  State<KhataLogo> createState() => _KhataLogoState();
}

class _KhataLogoState extends State<KhataLogo>
    with SingleTickerProviderStateMixin {
  AnimationController? _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    if (widget.showShimmer) {
      _shimmerCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1900),
      )..repeat();
    }
  }

  @override
  void didUpdateWidget(covariant KhataLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showShimmer && _shimmerCtrl == null) {
      _shimmerCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1900),
      )..repeat();
    } else if (!widget.showShimmer && _shimmerCtrl != null) {
      _shimmerCtrl?.dispose();
      _shimmerCtrl = null;
    }
  }

  @override
  void dispose() {
    _shimmerCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final radius = s * 0.285;
    final rimWidth = math.max(1.15, s * 0.032);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF3E7D2),
            Color(0xFFCBB189),
            Color(0xFF9E845C),
            Color(0xFFE7D6BA),
          ],
          stops: [0.0, 0.35, 0.72, 1.0],
        ),
        boxShadow: widget.showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.56 : 0.24),
                  blurRadius: s * 0.34,
                  spreadRadius: s * 0.01,
                  offset: Offset(0, s * 0.14),
                ),
                BoxShadow(
                  color: const Color(0xFFD9C3A3).withValues(
                    alpha: isDark ? 0.16 : 0.22,
                  ),
                  blurRadius: s * 0.42,
                  offset: Offset(0, s * 0.06),
                ),
              ]
            : null,
      ),
      padding: EdgeInsets.all(rimWidth),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(math.max(2, radius - rimWidth)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Matte obsidian face with subtle inner lighting
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.35, -0.45),
                  radius: 1.25,
                  colors: [
                    Color(0xFF1F2128),
                    Color(0xFF101116),
                    Color(0xFF0A0B0E),
                  ],
                  stops: [0.0, 0.58, 1.0],
                ),
              ),
            ),

            // Interlocking hollow-ribbon ₹ geometric mark
            CustomPaint(
              painter: _ObsidianRupeePainter(
                drawProgress: widget.drawProgress.clamp(0.0, 1.0),
              ),
            ),

            // Slow diagonal champagne metallic sheen
            if (_shimmerCtrl != null)
              AnimatedBuilder(
                animation: _shimmerCtrl!,
                builder: (context, _) {
                  final t = Curves.easeInOut.transform(_shimmerCtrl!.value);
                  final x = -1.6 + t * 3.2;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.5, -1.0),
                        end: Alignment(x + 0.5, 1.0),
                        colors: [
                          const Color(0xFFD9C3A3).withValues(alpha: 0.0),
                          const Color(0xFFF6EBD8).withValues(alpha: 0.22),
                          const Color(0xFFD9C3A3).withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ObsidianRupeePainter extends CustomPainter {
  const _ObsidianRupeePainter({required this.drawProgress});

  final double drawProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final scale = w / 100.0;

    // Hairline inner recess ring echoing the chamfered obsidian bezel
    final innerBevel = RRect.fromRectAndRadius(
      Rect.fromLTWH(2.2 * scale, 2.2 * scale, w - 4.4 * scale, h - 4.4 * scale),
      Radius.circular(23 * scale),
    );
    canvas.drawRRect(
      innerBevel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.7, 0.9 * scale)
        ..color = Colors.white.withValues(alpha: 0.06),
    );

    if (drawProgress <= 0.001) return;

    // Brushed-champagne metallic gradient across the monogram
    final champagneShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFF4E8D3),
        Color(0xFFD9C3A3),
        Color(0xFFAE9369),
        Color(0xFFEBDAC0),
      ],
      stops: [0.0, 0.40, 0.75, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    final strokeW = math.max(1.0, 2.9 * scale);
    final edgePaint = Paint()
      ..shader = champagneShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    // Subtle solid obsidian knockout backing so overlapping ribbons read woven
    final knockoutPaint = Paint()
      ..color = const Color(0xFF101116)
      ..style = PaintingStyle.fill;

    // Helper to scale 0..100 coordinates cleanly
    Offset pt(double x, double y) => Offset(x * scale, y * scale);

    // 1. Top angled hollow-ribbon bar
    final topBar = Path()
      ..moveTo(31 * scale, 23 * scale)
      ..lineTo(73 * scale, 23 * scale)
      ..lineTo(68 * scale, 31.5 * scale)
      ..lineTo(26 * scale, 31.5 * scale)
      ..close();

    // 2. Middle angled hollow-ribbon bar (sits behind the upper curve)
    final midBar = Path()
      ..moveTo(29 * scale, 37.5 * scale)
      ..lineTo(71 * scale, 37.5 * scale)
      ..lineTo(66 * scale, 46 * scale)
      ..lineTo(24 * scale, 46 * scale)
      ..close();

    // 3. Outer & inner ribbon paths of the curved bowl + diagonal leg
    final outerLeg = Path()
      ..moveTo(41 * scale, 23 * scale)
      ..cubicTo(
        60 * scale,
        23 * scale,
        66 * scale,
        36 * scale,
        60 * scale,
        49 * scale,
      )
      ..cubicTo(
        56 * scale,
        56.5 * scale,
        48 * scale,
        60.5 * scale,
        39.5 * scale,
        60.5 * scale,
      )
      ..lineTo(66 * scale, 80 * scale)
      ..lineTo(54 * scale, 80 * scale)
      ..lineTo(28.5 * scale, 59.5 * scale)
      ..lineTo(28.5 * scale, 52.5 * scale)
      ..lineTo(39 * scale, 52.5 * scale)
      ..cubicTo(
        48.5 * scale,
        52.5 * scale,
        53.5 * scale,
        46.5 * scale,
        51.5 * scale,
        38.5 * scale,
      )
      ..cubicTo(
        50 * scale,
        33 * scale,
        45.5 * scale,
        31.5 * scale,
        37.5 * scale,
        31.5 * scale,
      )
      ..close();

    if (drawProgress >= 0.995) {
      // Final crisp woven resting state (fast path for 120Hz top-bar rendering)
      canvas.drawPath(midBar, knockoutPaint);
      canvas.drawPath(midBar, edgePaint);

      canvas.drawPath(topBar, knockoutPaint);
      canvas.drawPath(topBar, edgePaint);

      // Subtle notch shadow around bowl where it weaves over middle bar
      canvas.drawPath(outerLeg, knockoutPaint);
      canvas.drawPath(outerLeg, edgePaint);

      // Clean inner dark groove inside top & mid bars on larger sizes
      if (w >= 44) {
        final groovePaint = Paint()
          ..color = const Color(0xFF0A0B0E).withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * scale;
        canvas.drawLine(pt(33, 27.2), pt(64, 27.2), groovePaint);
        canvas.drawLine(pt(31, 41.7), pt(62, 41.7), groovePaint);
      }
      return;
    }

    // Animated stroke trace-in sequence for luxury launch
    final fillReveal = ((drawProgress - 0.72) / 0.28).clamp(0.0, 1.0);
    if (fillReveal > 0) {
      final kAlpha = Paint()
        ..color = const Color(0xFF101116).withValues(alpha: fillReveal)
        ..style = PaintingStyle.fill;
      canvas.drawPath(midBar, kAlpha);
      canvas.drawPath(outerLeg, kAlpha);
    }

    _drawTrimmedPath(canvas, topBar, edgePaint, (drawProgress / 0.45).clamp(0.0, 1.0));
    _drawTrimmedPath(
      canvas,
      midBar,
      edgePaint,
      ((drawProgress - 0.16) / 0.48).clamp(0.0, 1.0),
    );
    _drawTrimmedPath(
      canvas,
      outerLeg,
      edgePaint,
      ((drawProgress - 0.28) / 0.72).clamp(0.0, 1.0),
    );
  }

  void _drawTrimmedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double progress,
  ) {
    if (progress <= 0.001) return;
    if (progress >= 0.999) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final ui.PathMetric metric in path.computeMetrics()) {
      final extract = metric.extractPath(0.0, metric.length * progress);
      canvas.drawPath(extract, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ObsidianRupeePainter oldDelegate) {
    return oldDelegate.drawProgress != drawProgress;
  }
}
