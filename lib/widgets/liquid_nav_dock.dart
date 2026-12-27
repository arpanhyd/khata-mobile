// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import 'glass_surface.dart';

class LiquidNavItem {
  const LiquidNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// 120Hz macOS/iOS-inspired Liquid Glass Bottom Navigation Dock.
///
/// Renders a luminous specular glass droplet behind the active tab that:
/// - Stretches horizontally (leading edge races ahead of trailing edge) and
///   squishes vertically mid-flight when switching tabs, then rebounds gently.
/// - Follows horizontal finger drags across the dock while magnifying cleanly
///   under the user's thumb.
/// - Uses zero [BackdropFilter] layers during motion so scrolling stays at 120fps.
class LiquidNavDock extends StatefulWidget {
  const LiquidNavDock({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onChanged,
  });

  final int currentIndex;
  final List<LiquidNavItem> items;
  final ValueChanged<int> onChanged;

  @override
  State<LiquidNavDock> createState() => _LiquidNavDockState();
}

class _LiquidNavDockState extends State<LiquidNavDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late double _startSlot;
  late double _endSlot;
  bool _dragging = false;
  double _dragSlot = 0.0;
  int _lastHapticIndex = 0;

  @override
  void initState() {
    super.initState();
    _startSlot = widget.currentIndex.toDouble();
    _endSlot = widget.currentIndex.toDouble();
    _dragSlot = _endSlot;
    _lastHapticIndex = widget.currentIndex;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..value = 1.0;
  }

  @override
  void didUpdateWidget(covariant LiquidNavDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && !_dragging) {
      final currentCenter = _currentAnimatedCenter();
      _startSlot = currentCenter;
      _endSlot = widget.currentIndex.toDouble();
      final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      _ctrl.duration = reduced
          ? Duration.zero
          : const Duration(milliseconds: 340);
      if (reduced) {
        _ctrl.value = 1.0;
      } else {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double _currentAnimatedCenter() {
    if (_ctrl.isCompleted) return _endSlot;
    final t = Curves.easeOutCubic.transform(_ctrl.value);
    return lerpDouble(_startSlot, _endSlot, t) ?? _endSlot;
  }

  ({double leftSlot, double rightSlot, double vInset}) _dropletGeometry() {
    if (_dragging) {
      final c = _dragSlot.clamp(0.0, (widget.items.length - 1).toDouble());
      return (leftSlot: c - 0.04, rightSlot: c + 1.04, vInset: -2.0);
    }

    final t = _ctrl.value;
    if (t >= 1.0 || (_endSlot - _startSlot).abs() < 0.001) {
      return (
        leftSlot: _endSlot,
        rightSlot: _endSlot + 1.0,
        vInset: 0.0,
      );
    }

    final leadT = Curves.easeOutExpo.transform(t);
    final trailRaw = ((t - 0.14) / 0.86).clamp(0.0, 1.0);
    final trailT = Curves.easeOutBack.transform(trailRaw);

    final movingRight = _endSlot > _startSlot;
    final leadPos = lerpDouble(_startSlot, _endSlot, leadT)!;
    final trailPos = lerpDouble(_startSlot, _endSlot, trailT)!;

    var left = movingRight ? trailPos : leadPos;
    var right = (movingRight ? leadPos : trailPos) + 1.0;
    if (right - left < 0.92) {
      final mid = (left + right) * 0.5;
      left = mid - 0.46;
      right = mid + 0.46;
    }

    final squish = math.sin(t * math.pi) * 3.0;
    return (leftSlot: left, rightSlot: right, vInset: squish);
  }

  void _handleDragStart(DragStartDetails details, double totalWidth) {
    if (totalWidth <= 0) return;
    HapticFeedback.selectionClick();
    final slotW = totalWidth / widget.items.length;
    final raw = (details.localPosition.dx / slotW) - 0.5;
    setState(() {
      _dragging = true;
      _dragSlot = raw.clamp(0.0, (widget.items.length - 1).toDouble());
      _lastHapticIndex = _dragSlot.round();
    });
  }

  void _handleDragUpdate(DragUpdateDetails details, double totalWidth) {
    if (totalWidth <= 0 || !_dragging) return;
    final slotW = totalWidth / widget.items.length;
    final raw = (details.localPosition.dx / slotW) - 0.5;
    final clamped = raw.clamp(0.0, (widget.items.length - 1).toDouble());
    final hovered = clamped.round();
    if (hovered != _lastHapticIndex) {
      _lastHapticIndex = hovered;
      HapticFeedback.selectionClick();
      widget.onChanged(hovered);
    }
    setState(() => _dragSlot = clamped);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    final target = _dragSlot.round().clamp(0, widget.items.length - 1);
    setState(() {
      _dragging = false;
      _startSlot = _dragSlot;
      _endSlot = target.toDouble();
    });
    _ctrl.forward(from: 0.0);
    if (target != widget.currentIndex) {
      widget.onChanged(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RepaintBoundary(
      child: GlassSurface(
        useBlur: false,
        borderRadius: BorderRadius.circular(28),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth;
            final count = widget.items.length;
            final slotW = maxW / count;

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (d) => _handleDragStart(d, maxW),
              onHorizontalDragUpdate: (d) => _handleDragUpdate(d, maxW),
              onHorizontalDragEnd: _handleDragEnd,
              onHorizontalDragCancel: () {
                if (_dragging) {
                  setState(() => _dragging = false);
                }
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Sliding, stretching liquid-glass capsule
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _ctrl,
                      builder: (context, _) {
                        final geo = _dropletGeometry();
                        final leftPx = (geo.leftSlot * slotW).clamp(0.0, maxW - slotW * 0.6);
                        final rightPx = (geo.rightSlot * slotW).clamp(leftPx + slotW * 0.6, maxW);
                        final widthPx = rightPx - leftPx;

                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: leftPx,
                              top: geo.vInset,
                              bottom: geo.vInset,
                              width: widthPx,
                              child: _LiquidDropletDecoration(
                                kc: kc,
                                isDark: isDark,
                                magnified: _dragging,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Tab slots
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        _buildTab(i, widget.items[i], kc),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTab(int index, LiquidNavItem item, KhataColors kc) {
    final active = widget.currentIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onChanged(index);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: AnimatedScale(
            scale: active ? 1.05 : 1.0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.icon,
                  size: 22,
                  color: active ? kc.primary : kc.inkMuted,
                ),
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active ? kc.primary : kc.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact sliding & stretching liquid-glass capsule for the 3-space switcher
/// (`Me | Family | Trips ▾`) in the Home top bar.
class LiquidSpaceSwitcher extends StatefulWidget {
  const LiquidSpaceSwitcher({
    super.key,
    required this.activeIndex,
    required this.labels,
    required this.showArrowAt,
    required this.onTapIndex,
  });

  final int activeIndex;
  final List<String> labels;
  final int showArrowAt;
  final ValueChanged<int> onTapIndex;

  @override
  State<LiquidSpaceSwitcher> createState() => _LiquidSpaceSwitcherState();
}

class _LiquidSpaceSwitcherState extends State<LiquidSpaceSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late double _startIdx;
  late double _endIdx;

  @override
  void initState() {
    super.initState();
    _startIdx = widget.activeIndex.toDouble();
    _endIdx = widget.activeIndex.toDouble();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..value = 1.0;
  }

  @override
  void didUpdateWidget(covariant LiquidSpaceSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex) {
      final t = Curves.easeOutCubic.transform(_ctrl.value);
      _startIdx = lerpDouble(_startIdx, _endIdx, t) ?? _endIdx;
      _endIdx = widget.activeIndex.toDouble();
      final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduced) {
        _ctrl.value = 1.0;
      } else {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Proportional widths tailored for ["Me", "Family", "Trips ▾"]
    const weights = [0.27, 0.35, 0.38];
    const starts = [0.0, 0.27, 0.62];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: kc.surfaceTonal,
        borderRadius: BorderRadius.circular(999),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 174.0;
          return SizedBox(
            width: maxW,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) {
                      final t = _ctrl.value;
                      final fromI = _startIdx.round().clamp(0, 2);
                      final toI = _endIdx.round().clamp(0, 2);
                      final fromLeft = starts[fromI] * maxW;
                      final fromRight = (starts[fromI] + weights[fromI]) * maxW;
                      final toLeft = starts[toI] * maxW;
                      final toRight = (starts[toI] + weights[toI]) * maxW;

                      double leftPx;
                      double rightPx;
                      if (t >= 1.0 || fromI == toI) {
                        leftPx = toLeft;
                        rightPx = toRight;
                      } else {
                        final leadT = Curves.easeOutExpo.transform(t);
                        final trailT = Curves.easeOutBack.transform(
                          ((t - 0.14) / 0.86).clamp(0.0, 1.0),
                        );
                        final movingRight = toI > fromI;
                        leftPx = lerpDouble(
                          fromLeft,
                          toLeft,
                          movingRight ? trailT : leadT,
                        )!;
                        rightPx = lerpDouble(
                          fromRight,
                          toRight,
                          movingRight ? leadT : trailT,
                        )!;
                      }
                      final squish = math.sin(t * math.pi) * 1.6;
                      return Stack(
                        children: [
                          Positioned(
                            left: leftPx.clamp(0.0, maxW - 24),
                            top: squish,
                            bottom: squish,
                            width: (rightPx - leftPx).clamp(24.0, maxW),
                            child: _LiquidDropletDecoration(
                              kc: kc,
                              isDark: isDark,
                              borderRadius: BorderRadius.circular(999),
                              surfaceMode: true,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < widget.labels.length; i++)
                      Expanded(
                        flex: (weights[i] * 100).round(),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onTapIndex(i);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 5,
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.labels[i],
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: widget.activeIndex == i
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: widget.activeIndex == i
                                            ? kc.ink
                                            : kc.inkMuted,
                                      ),
                                    ),
                                    if (widget.showArrowAt == i) ...[
                                      const SizedBox(width: 1),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 14,
                                        color: widget.activeIndex == i
                                            ? kc.primary
                                            : kc.inkMuted,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LiquidDropletDecoration extends StatelessWidget {
  const _LiquidDropletDecoration({
    required this.kc,
    required this.isDark,
    this.magnified = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.surfaceMode = false,
  });

  final KhataColors kc;
  final bool isDark;
  final bool magnified;
  final BorderRadius borderRadius;
  final bool surfaceMode;

  @override
  Widget build(BuildContext context) {
    final baseTop = surfaceMode
        ? (isDark ? kc.surface.withValues(alpha: 0.96) : Colors.white)
        : (isDark
            ? kc.primary.withValues(alpha: magnified ? 0.30 : 0.22)
            : Colors.white.withValues(alpha: magnified ? 0.88 : 0.72));
    final baseBottom = surfaceMode
        ? kc.surface
        : kc.primarySoft.withValues(alpha: magnified ? 0.95 : 0.85);
    final rimColor = surfaceMode
        ? (isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.95))
        : (isDark
            ? kc.primary.withValues(alpha: magnified ? 0.55 : 0.38)
            : Colors.white.withValues(alpha: magnified ? 0.98 : 0.88));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [baseTop, baseBottom],
        ),
        border: Border.all(color: rimColor, width: magnified ? 1.4 : 1.1),
        boxShadow: [
          BoxShadow(
            color: surfaceMode
                ? Colors.black.withValues(alpha: isDark ? 0.25 : 0.08)
                : kc.primary.withValues(alpha: magnified ? 0.26 : 0.16),
            blurRadius: magnified ? 16 : 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );
  }
}
