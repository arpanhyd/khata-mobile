// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Frosted glass surface with subtle blur, crisp light border, and soft shadow.
///
/// Caps blur sigma at 14 and caches [ImageFilter] instances to eliminate per-frame
/// allocation. Set [useBlur] to `false` inside scrollable lists (or while modal
/// sheets slide in) so scrolling and transitions stay locked at 120fps.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.padding,
    this.strong = false,
    this.blurSigma = 12,
    this.useBlur = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool strong;
  final double blurSigma;
  final bool useBlur;

  static final Map<double, ImageFilter> _blurCache = {};

  static ImageFilter _cachedFilter(double sigma) {
    final capped = sigma.clamp(0.0, 14.0);
    return _blurCache.putIfAbsent(
      capped,
      () => ImageFilter.blur(sigmaX: capped, sigmaY: capped),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final baseBg = strong ? kc.glassBgStrong : kc.glassBg;
    // Slightly boost opacity when BackdropFilter is off so text contrast stays crisp.
    final effectiveBg = useBlur
        ? baseBg
        : baseBg.withValues(alpha: strong ? 0.92 : 0.84);
    final effectiveSigma = blurSigma.clamp(0.0, 14.0);

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: borderRadius,
        border: Border.all(color: kc.glassBorder, width: 1),
      ),
      child: child,
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: kc.glassShadow,
            blurRadius: 24,
            spreadRadius: -10,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: useBlur && effectiveSigma > 0
            ? BackdropFilter(
                filter: _cachedFilter(effectiveSigma),
                child: content,
              )
            : content,
      ),
    );
  }
}
