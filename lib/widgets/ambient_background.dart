import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Slow-moving gradient orbs positioned behind frosted glass surfaces so the
/// translucent blur feels warm, alive, and dimensional. Automatically pauses
/// when the device requests reduced motion.
class AmbientBackground extends StatefulWidget {
  const AmbientBackground({super.key});

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && _controller.isAnimating) {
      _controller.stop();
    } else if (!disableAnimations && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Container(
          color: kc.canvas,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final s1 = math.sin(t * math.pi);
              final c1 = math.cos(t * math.pi);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: -70 + s1 * 48,
                    left: -80 + t * 56,
                    child: _SoftOrb(size: 310, color: kc.orb1),
                  ),
                  Positioned(
                    top: 60 + t * 72,
                    right: -100 + c1 * 42,
                    child: _SoftOrb(size: 290, color: kc.orb2),
                  ),
                  Positioned(
                    top: 320 - t * 44,
                    left: -90 + s1 * 64,
                    child: _SoftOrb(size: 270, color: kc.orb3),
                  ),
                  Positioned(
                    bottom: -60 - s1 * 38,
                    right: -60 - t * 48,
                    child: _SoftOrb(size: 260, color: kc.orb4),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SoftOrb extends StatelessWidget {
  const _SoftOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.45),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }
}
