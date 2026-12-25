import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../widgets/add_expense_sheet.dart';
import '../widgets/ambient_background.dart';
import '../widgets/flying_pill.dart';
import '../widgets/glass_surface.dart';
import '../widgets/smart_entry_sheet.dart';
import 'family_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'trips_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});

  final KhataStore store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _heroAmountKey = GlobalKey();
  int _tabIndex = 0;
  int _heroPulseTrigger = 0;
  bool _sheetOpen = false;

  Rect? _heroRect() {
    final box = _heroAmountKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _triggerHeroPulse() {
    setState(() => _heroPulseTrigger++);
  }

  Future<void> _openAddSheet({Expense? editing}) async {
    HapticFeedback.lightImpact();
    setState(() => _sheetOpen = true);

    final result = await showModalBottomSheet<AddExpenseResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.khata.scrim,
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

    // Switch to Home + matching space so user sees the signature flying amount!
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.khata.scrim,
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
              // Slow-moving ambient gradient orbs behind frosted glass
              const Positioned.fill(child: AmbientBackground()),

              // Screens
              IndexedStack(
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

              // Morphing Expressive FAB
              Positioned(
                right: 18,
                bottom: 92 + MediaQuery.paddingOf(context).bottom,
                child: AnimatedScale(
                  scale: _sheetOpen ? 0.35 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: _sheetOpen ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 160),
                    child: Material(
                      color: kc.primary,
                      elevation: 10,
                      shadowColor: kc.primary.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => _openAddSheet(),
                        child: SizedBox(
                          width: 62,
                          height: 62,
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
              ),

              // Floating Frosted Glass Bottom Navigation Dock
              Positioned(
                left: 14,
                right: 14,
                bottom: 14 + MediaQuery.paddingOf(context).bottom,
                child: GlassSurface(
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _tabIndex = index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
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
