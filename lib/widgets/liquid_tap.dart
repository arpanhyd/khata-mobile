import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';

/// Lightweight 120Hz liquid-glass press feedback wrapper.
///
/// Renders a crisp press-squish scale + an expanding specular glass highlight
/// centered at the touch point with a subtle luminous rim border—using zero
/// extra [BackdropFilter] layers so scrolling and taps stay locked at 120fps.
class LiquidTap extends StatefulWidget {
  const LiquidTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.pressScale = 0.96,
    this.haptic = true,
    this.sheenColor,
    this.rimColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final double pressScale;
  final bool haptic;
  final Color? sheenColor;
  final Color? rimColor;

  @override
  State<LiquidTap> createState() => _LiquidTapState();
}

class _LiquidTapState extends State<LiquidTap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheenCtrl;
  Offset _localTap = Offset.zero;
  Size _size = Size.zero;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _sheenCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void dispose() {
    _sheenCtrl.dispose();
    super.dispose();
  }

  void _onDown(TapDownDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    final box = context.findRenderObject() as RenderBox?;
    setState(() {
      _pressed = true;
      _localTap = details.localPosition;
      _size = box?.size ?? Size.zero;
    });
    _sheenCtrl.forward(from: 0.0);
  }

  void _onRelease() {
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final kc = context.khata;
    final sheen = widget.sheenColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.55));
    final rim = widget.rimColor ??
        (isDark
            ? kc.primary.withValues(alpha: 0.42)
            : Colors.white.withValues(alpha: 0.92));

    final alignment = (_size.width > 0 && _size.height > 0)
        ? Alignment(
            ((_localTap.dx / _size.width) * 2 - 1).clamp(-1.0, 1.0),
            ((_localTap.dy / _size.height) * 2 - 1).clamp(-1.0, 1.0),
          )
        : Alignment.center;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _onDown,
      onTapUp: (_) => _onRelease(),
      onTapCancel: _onRelease,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: (reduced || !_pressed) ? 1.0 : widget.pressScale,
        duration: reduced
            ? Duration.zero
            : Duration(milliseconds: _pressed ? 55 : 110),
        curve: Curves.easeOutCubic,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (!reduced)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _sheenCtrl,
                    builder: (context, _) {
                      final v = _sheenCtrl.value;
                      if (v <= 0 || v >= 1.0 && !_pressed) {
                        return const SizedBox.shrink();
                      }
                      final t = Curves.easeOutQuart.transform(v);
                      final alpha = _pressed ? (0.45 + 0.55 * (1 - t * 0.4)) : (1 - t);
                      if (alpha <= 0.01) return const SizedBox.shrink();

                      return ClipRRect(
                        borderRadius: widget.borderRadius,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: widget.borderRadius,
                            border: Border.all(
                              color: rim.withValues(alpha: (alpha * 0.85).clamp(0.0, 1.0)),
                              width: 1.2,
                            ),
                            gradient: RadialGradient(
                              center: alignment,
                              radius: 0.35 + t * 1.15,
                              colors: [
                                sheen.withValues(alpha: (sheen.a * alpha).clamp(0.0, 1.0)),
                                kc.primary.withValues(alpha: (0.10 * alpha).clamp(0.0, 1.0)),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.48, 1.0],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
