// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Launches a glowing amount pill ("+₹250") along a crisp curved Bezier arc
/// from [originRect] straight into [targetRect], then calls [onLand].
void launchFlyingAmountPill({
  required BuildContext context,
  required String label,
  required Rect? originRect,
  required Rect? targetRect,
  required VoidCallback onLand,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  if (reduced || originRect == null || targetRect == null) {
    onLand();
    return;
  }

  final overlay = Overlay.of(context, rootOverlay: true);
  final kc = context.khata;
  final start = originRect.center;
  final end = Offset(
    targetRect.left + targetRect.width * 0.42,
    targetRect.center.dy,
  );
  final control = Offset(
    (start.dx < end.dx ? start.dx : end.dx) - 44,
    (start.dy + end.dy) * 0.5,
  );

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _FlyingPillOverlay(
      label: label,
      start: start,
      control: control,
      end: end,
      bgColor: kc.primary,
      fgColor: kc.primaryFg,
      onDone: () {
        entry.remove();
        onLand();
      },
    ),
  );

  overlay.insert(entry);
}

class _FlyingPillOverlay extends StatefulWidget {
  const _FlyingPillOverlay({
    required this.label,
    required this.start,
    required this.control,
    required this.end,
    required this.bgColor,
    required this.fgColor,
    required this.onDone,
  });

  final String label;
  final Offset start;
  final Offset control;
  final Offset end;
  final Color bgColor;
  final Color fgColor;
  final VoidCallback onDone;

  @override
  State<_FlyingPillOverlay> createState() => _FlyingPillOverlayState();
}

class _FlyingPillOverlayState extends State<_FlyingPillOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final raw = _controller.value;
          final t = Curves.easeOutExpo.transform(raw);
          final inv = 1 - t;
          final x = inv * inv * widget.start.dx +
              2 * inv * t * widget.control.dx +
              t * t * widget.end.dx;
          final y = inv * inv * widget.start.dy +
              2 * inv * t * widget.control.dy +
              t * t * widget.end.dy;
          final scale = 1.0 - t * 0.34;
          final opacity = raw > 0.78 ? (1 - raw) / 0.22 : 1.0;

          return Stack(
            children: [
              Positioned(
                left: x,
                top: y,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, -0.5),
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: scale,
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: widget.bgColor,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: widget.bgColor.withValues(alpha: 0.45),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Text(
                            widget.label,
                            style: TextStyle(
                              color: widget.fgColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
