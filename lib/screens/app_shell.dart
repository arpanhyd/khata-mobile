import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../services/app_updater.dart';
import '../services/auto_capture_service.dart';
import '../services/notification_service.dart';
import '../services/sms_tx_parser.dart';
import '../widgets/add_expense_sheet.dart';
import '../widgets/ambient_background.dart';
import '../widgets/flying_pill.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/smart_entry_sheet.dart';
import 'family_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'trips_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.store,
    this.enableUpdateCheck = false,
    this.enableAutoCapture = false,
  });

  final KhataStore store;
  final bool enableUpdateCheck;
  final bool enableAutoCapture;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _sheetAnimStyle = AnimationStyle(
    duration: Duration(milliseconds: 220),
    reverseDuration: Duration(milliseconds: 160),
  );

  final _heroAmountKey = GlobalKey();
  int _tabIndex = 0;
  int _heroPulseTrigger = 0;
  bool _sheetOpen = false;
  bool _isScrolling = false;
  Timer? _scrollIdleTimer;
  StreamSubscription<AutoCaptureRawEvent>? _autoCaptureSub;

  @override
  void initState() {
    super.initState();
    if (widget.enableAutoCapture) {
      WidgetsBinding.instance.addObserver(this);
      _autoCaptureSub = AutoCaptureService.liveEvents().listen((event) {
        _handleAutoEvent(event);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _drainAutoPending();
      });
    }
    if (widget.enableUpdateCheck) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForUpdatesOnLaunch();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.enableAutoCapture && state == AppLifecycleState.resumed) {
      _drainAutoPending();
    }
  }

  Future<void> _drainAutoPending() async {
    final events = await AutoCaptureService.drainPendingEvents();
    if (events.isEmpty || !mounted) return;
    final added = await widget.store.ingestAutoCaptureBatch(events);
    if (!mounted || added.isEmpty) return;
    _triggerHeroPulse();
    final total = added.fold<int>(0, (s, e) => s + e.amountPaise);
    final label = added.length == 1
        ? 'Auto-logged ${formatINR(added.first.amountPaise)} · ${added.first.title}'
        : 'Auto-logged ${added.length} expenses (${formatINR(total)})';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(label)),
    );
  }

  Future<void> _handleAutoEvent(AutoCaptureRawEvent event) async {
    final exp = await widget.store.ingestAutoCaptureEvent(event);
    if (!mounted || exp == null) return;
    _triggerHeroPulse();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Auto-logged ${formatINR(exp.amountPaise)} · ${exp.title}'),
      ),
    );
  }

  Future<void> _checkForUpdatesOnLaunch() async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    if (!widget.store.askedNotifPermission) {
      await widget.store.markNotifPermissionPrompted();
      await NotificationService.requestPermission();
    }
    if (!mounted) return;
    final info = await AppUpdater().checkForUpdate();
    if (!mounted || info == null || !info.hasUpdate) return;
    if (widget.store.notifUpdatesEnabled) {
      await NotificationService.showUpdateNotification(info);
    }
    if (!mounted) return;
    await showAppUpdateDialog(context, info);
  }

  @override
  void dispose() {
    if (widget.enableAutoCapture) {
      WidgetsBinding.instance.removeObserver(this);
      _autoCaptureSub?.cancel();
    }
    _scrollIdleTimer?.cancel();
    super.dispose();
  }

  Rect? _heroRect() {
    final box = _heroAmountKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _triggerHeroPulse() {
    setState(() => _heroPulseTrigger++);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      _scrollIdleTimer?.cancel();
      if (!_isScrolling) setState(() => _isScrolling = true);
    } else if (notification is ScrollEndNotification) {
      _scrollIdleTimer?.cancel();
      _scrollIdleTimer = Timer(const Duration(milliseconds: 120), () {
        if (mounted && _isScrolling) setState(() => _isScrolling = false);
      });
    }
    return false;
  }

  Future<void> _openAddSheet({Expense? editing}) async {
    HapticFeedback.lightImpact();
    setState(() => _sheetOpen = true);

    final result = await showModalBottomSheet<AddExpenseResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.khata.scrim,
      sheetAnimationStyle: _sheetAnimStyle,
      builder: (ctx) => AddExpenseSheet(
        store: widget.store,
        editingExpense: editing,
        onSubmitted: (res) => Navigator.of(ctx).pop(res),
      ),
    );

    if (!mounted) return;
    setState(() => _sheetOpen = false);

    if (result == null) return;

    if (result.isEdit) {
      widget.store.updateExpense(result.expense);
      _triggerHeroPulse();
      return;
    }

    if (_tabIndex != 0) setState(() => _tabIndex = 0);
    widget.store.setActiveSpace(
      result.expense.space,
      tripId: result.expense.tripId,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      launchFlyingAmountPill(
        context: context,
        label: '+${formatINR(result.expense.amountPaise)}',
        originRect: result.originRect,
        targetRect: _heroRect(),
        onLand: () {
          if (!mounted) return;
          widget.store.addExpense(result.expense);
          _triggerHeroPulse();
        },
      );
    });
  }

  Future<void> _openSmartEntry() async {
    HapticFeedback.lightImpact();
    setState(() => _sheetOpen = true);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.khata.scrim,
      sheetAnimationStyle: _sheetAnimStyle,
      builder: (ctx) => SmartEntrySheet(
        store: widget.store,
        onExpenseAdded: (expense, originRect) {
          if (!mounted) return;
          if (_tabIndex != 0) setState(() => _tabIndex = 0);
          widget.store.setActiveSpace(expense.space, tripId: expense.tripId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            launchFlyingAmountPill(
              context: context,
              label: '+${formatINR(expense.amountPaise)}',
              originRect: originRect,
              targetRect: _heroRect(),
              onLand: () {
                if (!mounted) return;
                _triggerHeroPulse();
              },
            );
          });
        },
      ),
    );

    if (!mounted) return;
    setState(() => _sheetOpen = false);
  }

  void _handleDelete(Expense expense) {
    final removed = widget.store.deleteExpense(expense.id);
    if (removed == null) return;
    _triggerHeroPulse();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 94),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          content: Text(
            'Deleted ${formatINR(removed.amountPaise)} · ${removed.title}',
          ),
          action: SnackBarAction(
            label: 'UNDO',
            textColor: context.khata.primary,
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.store.undoDelete();
              _triggerHeroPulse();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        return Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              // Ambient orbs pause automatically while scrolling or sheet is open.
              Positioned.fill(
                child: AmbientBackground(paused: _sheetOpen || _isScrolling),
              ),

              // Screens wrapped in ScrollNotification listener
              NotificationListener<ScrollNotification>(
                onNotification: _onScrollNotification,
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    HomeScreen(
                      store: widget.store,
                      heroAmountKey: _heroAmountKey,
                      heroPulseTrigger: _heroPulseTrigger,
                      onOpenSmartEntry: _openSmartEntry,
                      onEditExpense: (e) => _openAddSheet(editing: e),
                      onDeleteExpense: _handleDelete,
                    ),
                    FamilyScreen(store: widget.store),
                    TripsScreen(
                      store: widget.store,
                      onJumpToTripHome: (tripId) {
                        widget.store.setActiveTrip(tripId);
                        setState(() => _tabIndex = 0);
                      },
                    ),
                    SettingsScreen(store: widget.store),
                  ],
                ),
              ),

              // Morphing Expressive FAB with Liquid Glass tap
              Positioned(
                right: 18,
                bottom: 92 + MediaQuery.paddingOf(context).bottom,
                child: AnimatedScale(
                  scale: _sheetOpen ? 0.35 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    opacity: _sheetOpen ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 130),
                    child: LiquidTap(
                      borderRadius: BorderRadius.circular(22),
                      pressScale: 0.92,
                      onTap: () => _openAddSheet(),
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: kc.primary,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: kc.primary.withValues(alpha: 0.45),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          color: kc.primaryFg,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Floating Frosted Glass Bottom Navigation Dock
              Positioned(
                left: 14,
                right: 14,
                bottom: 14 + MediaQuery.paddingOf(context).bottom,
                child: GlassSurface(
                  blurSigma: 12,
                  borderRadius: BorderRadius.circular(28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      _navItem(0, Icons.home_rounded, 'Home', kc),
                      _navItem(1, Icons.group_rounded, 'Family', kc),
                      _navItem(2, Icons.flight_takeoff_rounded, 'Trips', kc),
                      _navItem(3, Icons.settings_rounded, 'Settings', kc),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _navItem(int index, IconData icon, String label, KhataColors kc) {
    final active = _tabIndex == index;
    return Expanded(
      child: LiquidTap(
        borderRadius: BorderRadius.circular(22),
        pressScale: 0.94,
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? kc.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: active ? kc.primary : kc.inkMuted,
              ),
              const SizedBox(height: 2),
              Text(
                label,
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
    );
  }
}
