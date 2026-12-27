// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Static ambient gradient orbs positioned behind frosted surfaces.
/// Wrapped in a [RepaintBoundary] with zero per-frame animation ticks so UI
/// scrolling, typing, and modal transitions remain locked at 120Hz.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, this.paused = true});

  final bool paused;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Container(
          color: kc.canvas,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: -55,
                left: -65,
                child: _SoftOrb(size: 310, color: kc.orb1),
              ),
              Positioned(
                top: 78,
                right: -85,
                child: _SoftOrb(size: 290, color: kc.orb2),
              ),
              Positioned(
                top: 310,
                left: -70,
                child: _SoftOrb(size: 270, color: kc.orb3),
              ),
              Positioned(
                bottom: -55,
                right: -65,
                child: _SoftOrb(size: 260, color: kc.orb4),
              ),
            ],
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
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
    );
  }
}
