import 'dart:async';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import 'ambient_background.dart';
import 'khata_logo.dart';

/// Displays an animated Khata logo loading screen on launch and performs a
/// GPU-composited fluid morph into [child] once [store.loaded] is ready.
class KhataLaunchGate extends StatefulWidget {
  const KhataLaunchGate({
    super.key,
    required this.store,
    required this.child,
    this.minDisplayDuration = const Duration(milliseconds: 650),
    this.transitionDuration = const Duration(milliseconds: 380),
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

  late final Animation<double> _exitCurve;
  late final Animation<double> _appFade;
  late final Animation<double> _appScale;
  late final Animation<Offset> _appSlide;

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
      duration: const Duration(milliseconds: 520),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
    );

    _logoScale = CurvedAnimation(
      parent: _introCtrl,
      curve: Curves.easeOutBack,
    ).drive(Tween<double>(begin: 0.76, end: 1.0));

    _textOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
    );

    _textSlide = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.20, 1.0, curve: Curves.easeOutQuart),
    ).drive(Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero));

    _exitCurve = CurvedAnimation(
      parent: _exitCtrl,
      curve: Curves.easeOutCubic,
    );
    _appFade = _exitCurve;
    _appScale = _exitCurve.drive(Tween<double>(begin: 0.96, end: 1.0));
    _appSlide = _exitCurve.drive(
      Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero),
    );

    _splashFade = _exitCurve.drive(Tween<double>(begin: 1.0, end: 0.0));
    _splashScale = _exitCurve.drive(Tween<double>(begin: 1.0, end: 1.09));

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

    final kc = context.khata;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_transitionStarted)
          RepaintBoundary(
            child: FadeTransition(
              opacity: _appFade,
              child: SlideTransition(
                position: _appSlide,
                child: ScaleTransition(
                  scale: _appScale,
                  child: keyedChild,
                ),
              ),
            ),
          ),

        IgnorePointer(
          ignoring: _transitionStarted,
          child: FadeTransition(
            opacity: _splashFade,
            child: ScaleTransition(
              scale: _splashScale,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const AmbientBackground(paused: true),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 148,
                                height: 148,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      kc.primary.withValues(alpha: 0.22),
                                      kc.primary.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                              ScaleTransition(
                                scale: _logoScale,
                                child: KhataLogo(
                                  size: 96,
                                  showShimmer: !_transitionStarted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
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
                                  const SizedBox(height: 24),
                                  SizedBox(
                                    width: 108,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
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
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
