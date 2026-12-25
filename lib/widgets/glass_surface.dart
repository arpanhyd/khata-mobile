import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Frosted glass surface with subtle blur, crisp light border, and soft shadow.
/// Used exclusively for: top bar, bottom nav dock, hero summary card, and add sheet.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.padding,
    this.strong = false,
    this.blurSigma = 22,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool strong;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final bg = strong ? kc.glassBgStrong : kc.glassBg;

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: kc.glassShadow,
            blurRadius: 34,
            spreadRadius: -14,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: borderRadius,
              border: Border.all(color: kc.glassBorder, width: 1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
