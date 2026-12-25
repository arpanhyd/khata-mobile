import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Custom vector Khata emblem: frosted emerald/theme squircle with an
/// expressive ledger bookmark fold, crisp rupee geometry, and optional
/// diagonal liquid-glass sheen.
class KhataLogo extends StatefulWidget {
  const KhataLogo({
    super.key,
    this.size = 88,
    this.showShimmer = false,
    this.showShadow = true,
  });

  final double size;
  final bool showShimmer;
  final bool showShadow;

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
        duration: const Duration(milliseconds: 1500),
      )..repeat();
    }
  }

  @override
  void didUpdateWidget(covariant KhataLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showShimmer && _shimmerCtrl == null) {
      _shimmerCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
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
    final kc = context.khata;
    final radius = widget.size * 0.28;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseDeep = Color.lerp(
      kc.primary,
      isDark ? Colors.black : const Color(0xFF062C22),
      0.28,
    )!;
    final highlightTop = Color.lerp(kc.primary, Colors.white, 0.22)!;

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [highlightTop, kc.primary, baseDeep],
          stops: const [0.0, 0.48, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.28 : 0.45),
          width: math.max(1.0, widget.size * 0.018),
        ),
        boxShadow: widget.showShadow
            ? [
                BoxShadow(
                  color: kc.primary.withValues(alpha: isDark ? 0.42 : 0.34),
                  blurRadius: widget.size * 0.36,
                  spreadRadius: widget.size * 0.02,
                  offset: Offset(0, widget.size * 0.14),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _KhataMarkPainter(
                markColor: kc.primaryFg,
                foldColor: Colors.white.withValues(alpha: 0.24),
              ),
            ),
            if (_shimmerCtrl != null)
              AnimatedBuilder(
                animation: _shimmerCtrl!,
                builder: (context, _) {
                  final t = Curves.easeInOut.transform(_shimmerCtrl!.value);
                  final x = -1.4 + t * 2.8;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.6, -1.0),
                        end: Alignment(x + 0.6, 1.0),
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.32),
                          Colors.white.withValues(alpha: 0.0),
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

class _KhataMarkPainter extends CustomPainter {
  const _KhataMarkPainter({
    required this.markColor,
    required this.foldColor,
  });

  final Color markColor;
  final Color foldColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle top-left glass specular arc
    final glossPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final glossPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.85, 0)
      ..quadraticBezierTo(w * 0.36, h * 0.26, 0, h * 0.68)
      ..close();
    canvas.drawPath(glossPath, glossPaint);

    // Subtle ledger bookmark ribbon in top-right corner
    final foldPaint = Paint()
      ..color = foldColor
      ..style = PaintingStyle.fill;
    final ribbon = Path()
      ..moveTo(w * 0.69, 0)
      ..lineTo(w * 0.84, 0)
      ..lineTo(w * 0.84, h * 0.29)
      ..lineTo(w * 0.765, h * 0.22)
      ..lineTo(w * 0.69, h * 0.29)
      ..close();
    canvas.drawPath(ribbon, foldPaint);

    // Crisp geometric Rupee (₹) mark centered slightly optically lower
    final stroke = Paint()
      ..color = markColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.092
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final left = w * 0.31;
    final right = w * 0.69;
    final topBarY = h * 0.30;
    final midBarY = h * 0.44;
    final curveBottomY = h * 0.59;
    final footX = w * 0.61;
    final footY = h * 0.77;

    // Top horizontal bar
    canvas.drawLine(Offset(left, topBarY), Offset(right, topBarY), stroke);
    // Second horizontal bar
    canvas.drawLine(Offset(left, midBarY), Offset(right, midBarY), stroke);

    // Curved bowl + diagonal leg
    final rupeeCurve = Path()
      ..moveTo(w * 0.42, topBarY)
      ..lineTo(w * 0.49, topBarY)
      ..cubicTo(
        w * 0.65,
        topBarY,
        w * 0.65,
        curveBottomY,
        w * 0.43,
        curveBottomY,
      )
      ..lineTo(left, curveBottomY)
      ..lineTo(footX, footY);
    canvas.drawPath(rupeeCurve, stroke);
  }

  @override
  bool shouldRepaint(covariant _KhataMarkPainter oldDelegate) =>
      oldDelegate.markColor != markColor || oldDelegate.foldColor != foldColor;
}
