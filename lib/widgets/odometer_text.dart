import 'package:flutter/material.dart';

/// Rolling digit odometer for Indian rupee amounts (e.g. "₹1,25,000").
/// Each digit smoothly rolls into place vertically when the value changes.
class OdometerText extends StatelessWidget {
  const OdometerText({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 520),
  });

  final String text;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final effectiveStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (reduced) {
      return Text(text, style: effectiveStyle, maxLines: 1);
    }

    final chars = text.split('');
    final lineHeight = (effectiveStyle.fontSize ?? 32) *
        (effectiveStyle.height ?? 1.12);

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < chars.length; i++)
              _buildSlot(
                char: chars[i],
                indexFromRight: chars.length - 1 - i,
                style: effectiveStyle,
                slotHeight: lineHeight,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlot({
    required String char,
    required int indexFromRight,
    required TextStyle style,
    required double slotHeight,
  }) {
    final digit = int.tryParse(char);
    if (digit == null) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, anim) =>
            FadeTransition(opacity: anim, child: child),
        child: SizedBox(
          key: ValueKey('sep-$indexFromRight-$char'),
          height: slotHeight,
          child: Center(child: Text(char, style: style)),
        ),
      );
    }

    return _DigitReel(
      key: ValueKey('digit-$indexFromRight'),
      digit: digit,
      style: style,
      slotHeight: slotHeight,
      duration: duration,
    );
  }
}

class _DigitReel extends StatelessWidget {
  const _DigitReel({
    super.key,
    required this.digit,
    required this.style,
    required this.slotHeight,
    required this.duration,
  });

  final int digit;
  final TextStyle style;
  final double slotHeight;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: slotHeight,
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: digit.toDouble()),
          duration: duration,
          curve: const Cubic(0.22, 1.12, 0.36, 1.0),
          builder: (context, value, _) {
            final baseDigit = value.floor().clamp(0, 9);
            final nextDigit = (baseDigit + 1).clamp(0, 9);
            final frac = value - baseDigit;

            return Stack(
              alignment: Alignment.center,
              children: [
                // Invisible spacer guarantees exact glyph width
                Opacity(
                  opacity: 0,
                  child: Text('$digit', style: style),
                ),
                Transform.translate(
                  offset: Offset(0, -frac * slotHeight),
                  child: Text('$baseDigit', style: style),
                ),
                if (frac > 0.001)
                  Transform.translate(
                    offset: Offset(0, (1 - frac) * slotHeight),
                    child: Text('$nextDigit', style: style),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
