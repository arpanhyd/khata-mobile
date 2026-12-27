// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:async';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import 'khata_logo.dart';

/// Luxury editorial startup gate for Khata:
/// 1. Matches the Obsidian Vault (#090A0D) / Warm Ivory (#F7F5F0) canvas with
///    a whisper-subtle champagne radial bloom.
/// 2. Traces the interlocking ₹ monogram strokes in smoothly (zero bounce).
/// 3. Reveals the Instrument Serif "Khata" wordmark and Geist Mono caption.
/// 4. Expands a 1px champagne hairline horizon loader from center.
/// 5. Performs a silky vault dissolve into [child] once [store.loaded] is ready.
class KhataLaunchGate extends StatefulWidget {
  const KhataLaunchGate({
    super.key,
    required this.store,
    required this.child,
    this.minDisplayDuration = const Duration(milliseconds: 1050),
    this.transitionDuration = const Duration(milliseconds: 420),
    this.onSplashFinished,
  });

  final KhataStore store;
  final Widget child;
  final Duration minDisplayDuration;
  final Duration transitionDuration;
  final VoidCallback? onSplashFinished;

  @override
  State<KhataLaunchGate> createState() => _KhataLaunchGateState();
}

class _KhataLaunchGateState extends State<KhataLaunchGate>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _exitCtrl;
  late final Animation<double> _drawProgress;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _ruleScale;

  late final Animation<double> _exitCurve;
  late final Animation<double> _appFade;
  late final Animation<double> _appScale;
  late final Animation<double> _splashFade;
  late final Animation<double> _splashScale;

  final GlobalKey _appChildKey = GlobalKey();
  Timer? _minHoldTimer;
  bool _minTimeElapsed = false;
  bool _transitionStarted = false;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
    );

    _logoOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.22, curve: Curves.easeOut),
    );

    _drawProgress = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.04, 0.78, curve: Curves.easeOutQuart),
    );

    _textOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.38, 0.90, curve: Curves.easeOutCubic),
    );

    _textSlide = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.34, 0.95, curve: Curves.easeOutQuart),
    ).drive(Tween<Offset>(begin: const Offset(0, 0.16), end: Offset.zero));

    _ruleScale = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.42, 1.0, curve: Curves.easeOutExpo),
    );

    _exitCurve = CurvedAnimation(
      parent: _exitCtrl,
      curve: Curves.easeOutCubic,
    );
    _appFade = _exitCurve;
    _appScale = _exitCurve.drive(Tween<double>(begin: 0.985, end: 1.0));
    _splashFade = _exitCurve.drive(Tween<double>(begin: 1.0, end: 0.0));
    _splashScale = _exitCurve.drive(Tween<double>(begin: 1.0, end: 1.035));

    _introCtrl.forward();
    widget.store.addListener(_maybeStartTransition);

    _minHoldTimer = Timer(widget.minDisplayDuration, () {
      _minTimeElapsed = true;
      _maybeStartTransition();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartTransition());
  }

  void _maybeStartTransition() {
    if (!mounted || _transitionStarted) return;
    if (!widget.store.loaded || !_minTimeElapsed) return;

    setState(() => _transitionStarted = true);
    widget.store.removeListener(_maybeStartTransition);

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _exitCtrl.duration = const Duration(milliseconds: 140);
    }

    _exitCtrl.forward().then((_) {
      if (!mounted) return;
      setState(() => _splashDone = true);
      widget.onSplashFinished?.call();
    });
  }

  @override
  void dispose() {
    _minHoldTimer?.cancel();
    widget.store.removeListener(_maybeStartTransition);
    _introCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyedChild = KeyedSubtree(key: _appChildKey, child: widget.child);
    if (_splashDone) {
      return keyedChild;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF090A0D) : const Color(0xFFF7F5F0);
    final wordmarkColor =
        isDark ? const Color(0xFFF6F1E7) : const Color(0xFF141311);
    final captionColor =
        isDark ? const Color(0xFFA79C8A) : const Color(0xFF6B655B);
    final champagne =
        isDark ? const Color(0xFFD9C3A3) : const Color(0xFF8C7351);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_transitionStarted)
          RepaintBoundary(
            child: FadeTransition(
              opacity: _appFade,
              child: ScaleTransition(
                scale: _appScale,
                child: keyedChild,
              ),
            ),
          ),

        IgnorePointer(
          ignoring: _transitionStarted,
          child: FadeTransition(
            opacity: _splashFade,
            child: ScaleTransition(
              scale: _splashScale,
              child: ColoredBox(
                color: bgColor,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Whisper-subtle champagne radial bloom
                    Center(
                      child: Container(
                        width: 320,
                        height: 320,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              champagne.withValues(alpha: isDark ? 0.14 : 0.12),
                              champagne.withValues(alpha: 0.0),
                            ],
                            stops: const [0.0, 0.72],
                          ),
                        ),
                      ),
                    ),

                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Vector trace-in Obsidian ₹ seal + slow metallic sheen
                            AnimatedBuilder(
                              animation: _introCtrl,
                              builder: (context, _) => Opacity(
                                opacity: _logoOpacity.value,
                                child: KhataLogo(
                                  size: 104,
                                  drawProgress: _drawProgress.value,
                                  showShimmer: !_transitionStarted &&
                                      _drawProgress.value > 0.75,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Editorial wordmark + mono caption + 1px horizon rule
                            FadeTransition(
                              opacity: _textOpacity,
                              child: SlideTransition(
                                position: _textSlide,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Khata',
                                      style: KhataType.display(
                                        fontSize: 44,
                                        color: wordmarkColor,
                                        letterSpacing: 0.4,
                                        height: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'PRIVATE LEDGER · 100% ON-DEVICE',
                                      textAlign: TextAlign.center,
                                      style: KhataType.mono(
                                        fontSize: 10,
                                        weight: FontWeight.w600,
                                        letterSpacing: 2.1,
                                        color: captionColor,
                                      ),
                                    ),
                                    const SizedBox(height: 26),
                                    // 1px symmetrical champagne horizon rule
                                    AnimatedBuilder(
                                      animation: _ruleScale,
                                      builder: (context, _) => SizedBox(
                                        width: 112,
                                        height: 1.5,
                                        child: Align(
                                          alignment: Alignment.center,
                                          child: FractionallySizedBox(
                                            widthFactor:
                                                _ruleScale.value.clamp(0.0, 1.0),
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    champagne.withValues(alpha: 0.0),
                                                    champagne,
                                                    champagne.withValues(alpha: 0.0),
                                                  ],
                                                ),
                                              ),
                                              child: const SizedBox.expand(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
