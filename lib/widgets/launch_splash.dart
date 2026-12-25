import 'dart:async';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import 'ambient_background.dart';
import 'khata_logo.dart';

/// Displays an animated Khata logo loading screen on launch and performs a
/// fluid scale-and-dissolve morph into [child] once [store.loaded] is ready.
class KhataLaunchGate extends StatefulWidget {
  const KhataLaunchGate({
    super.key,
    required this.store,
    required this.child,
    this.minDisplayDuration = const Duration(milliseconds: 1050),
    this.transitionDuration = const Duration(milliseconds: 560),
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
  late final Animation<double> _logoScale;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  Timer? _minHoldTimer;
  bool _minTimeElapsed = false;
  bool _transitionStarted = false;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
    );

    _logoScale = CurvedAnimation(
      parent: _introCtrl,
      curve: Curves.easeOutBack,
    ).drive(Tween<double>(begin: 0.72, end: 1.0));

    _textOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
    );

    _textSlide = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutQuart),
    ).drive(Tween<Offset>(begin: const Offset(0, 0.22), end: Offset.zero));

    _introCtrl.forward();
    widget.store.addListener(_maybeStartTransition);

    _minHoldTimer = Timer(widget.minDisplayDuration, () {
      _minTimeElapsed = true;
      _maybeStartTransition();
    });

    // In case the store was already loaded synchronously before initState
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartTransition());
  }

  void _maybeStartTransition() {
    if (!mounted || _transitionStarted) return;
    if (!widget.store.loaded || !_minTimeElapsed) return;

    _transitionStarted = true;
    widget.store.removeListener(_maybeStartTransition);

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _exitCtrl.duration = const Duration(milliseconds: 160);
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
    if (_splashDone) {
      return widget.child;
    }

    final kc = context.khata;
    final exitCurve = CurvedAnimation(
      parent: _exitCtrl,
      curve: Curves.easeInOutCubic,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // Incoming App Shell: smoothly scales & blooms in as splash dissolves
        AnimatedBuilder(
          animation: exitCurve,
          builder: (context, appChild) {
            final t = exitCurve.value;
            if (t == 0) {
              return const IgnorePointer(child: SizedBox.shrink());
            }
            return Transform.scale(
              scale: 0.94 + (0.06 * t),
              child: Transform.translate(
                offset: Offset(0, 22 * (1 - t)),
                child: Opacity(
                  opacity: Curves.easeOut.transform(t).clamp(0.0, 1.0),
                  child: appChild,
                ),
              ),
            );
          },
          child: widget.child,
        ),

        // Outgoing Loading Screen with Logo
        IgnorePointer(
          ignoring: _transitionStarted,
          child: AnimatedBuilder(
            animation: Listenable.merge([_introCtrl, exitCurve]),
            builder: (context, _) {
              final exitT = exitCurve.value;
              final fadeOut = (1.0 - exitT * 1.15).clamp(0.0, 1.0);
              final scaleOut = 1.0 + (0.14 * exitT);
              final liftOut = -24.0 * exitT;

              return Opacity(
                opacity: fadeOut,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AmbientBackground(paused: exitT > 0),
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, liftOut),
                        child: Transform.scale(
                          scale: scaleOut,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 152,
                                      height: 152,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            kc.primary.withValues(alpha: 0.24),
                                            kc.primary.withValues(alpha: 0.0),
                                          ],
                                        ),
                                      ),
                                    ),
                                    ScaleTransition(
                                      scale: _logoScale,
                                      child: const KhataLogo(
                                        size: 98,
                                        showShimmer: true,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                FadeTransition(
                                  opacity: _textOpacity,
                                  child: SlideTransition(
                                    position: _textSlide,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Khata',
                                          style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.9,
                                            color: kc.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Your calm rupee & split ledger',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: kc.inkMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 26),
                                        SizedBox(
                                          width: 112,
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            child: LinearProgressIndicator(
                                              minHeight: 4,
                                              backgroundColor: kc.surfaceTonal,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                kc.primary,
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
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
