import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../widgets/budget_dialogs.dart';
import '../widgets/budget_ring.dart';
import '../widgets/expense_row.dart';
import '../widgets/glass_surface.dart';
import '../widgets/khata_logo.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/odometer_text.dart';
import '../widgets/trip_dialogs.dart';
import '../widgets/trip_picker_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.heroAmountKey,
    required this.heroPulseTrigger,
    required this.onOpenSmartEntry,
    required this.onEditExpense,
    required this.onDeleteExpense,
  });

  final KhataStore store;
  final GlobalKey heroAmountKey;
  final int heroPulseTrigger;
  final VoidCallback onOpenSmartEntry;
  final ValueChanged<Expense> onEditExpense;
  final ValueChanged<Expense> onDeleteExpense;

  void _openTripSelector(BuildContext context) {
    showTripPickerSheet(
      context,
      store: store,
      onSelectTrip: (t) => store.setActiveTrip(t.id),
      onCreateTrip: () => showCreateTripDialog(context, store),
      onEditTrip: (t) => showEditTripDialog(context, store, t),
      onDeleteTrip: (t) => showDeleteTripDialog(context, store, t),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final space = store.activeSpace;
    final trip = store.activeTrip;
    final totalPaise = store.monthTotalPaise(space);
    final budgetPaise = store.budgetPaiseForSpace(space);
    final todayPaise = store.todayTotalPaise(space);
    final istNow = nowIst();
    final dayOfMonth = istNow.day.clamp(1, 31);
    final avgPaise = space == SpaceType.trip
        ? (totalPaise ~/ (trip?.members.length ?? 1))
        : (totalPaise ~/ dayOfMonth);
    final remainingPaise = budgetPaise - totalPaise;
    final percent = budgetPaise > 0 ? ((totalPaise * 100) ~/ budgetPaise) : 0;

    final subtitle = switch (space) {
      SpaceType.personal => '${formatIstMonthYear(DateTime.now())} · Personal',
      SpaceType.family => '${formatIstMonthYear(DateTime.now())} · Family Space',
      SpaceType.trip => trip == null
          ? 'Trip Space'
          : '${trip.name} · ${trip.members.map((m) => m.name).join(", ")}',
    };

    final rawList = store.expensesForSpace(space);
    final filter = store.activeCategoryFilter;
    final visibleList = filter == null
        ? rawList
        : rawList.where((e) => e.category == filter).toList();

    final grouped = <String, List<Expense>>{};
    final labels = <String, String>{};
    for (final e in visibleList) {
      final key = istDayKey(e.createdAtUtc);
      grouped.putIfAbsent(key, () => []).add(e);
      labels[key] = formatIstDayLabel(e.createdAtUtc, referenceIst: istNow);
    }

    final statusColor = percent >= 100
        ? kc.danger
        : percent >= 80
            ? kc.warm
            : kc.primary;
    final statusSoft = percent >= 100
        ? kc.dangerSoft
        : percent >= 80
            ? kc.warmSoft
            : kc.primarySoft;
    final statusLabel = percent >= 100
        ? 'Over budget'
        : percent >= 80
            ? 'Getting close'
            : 'On track';

    final tripBalance =
        space == SpaceType.trip && trip != null
            ? store.selfNetBalancePaise(trip.id)
            : 0;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Floating Frosted Top Bar (lightweight frosted decoration for 120Hz scroll)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: GlassSurface(
              useBlur: false,
              borderRadius: BorderRadius.circular(24),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: [
                  const KhataLogo(size: 32, showShadow: false),
                  const SizedBox(width: 8),
                  Text(
                    'Khata',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: kc.ink,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 3-tab Space Switcher Pill (Me | Family | Trips ▾)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: kc.surfaceTonal,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _spaceTab(
                                SpaceType.personal,
                                'Me',
                                kc,
                                onTap: () =>
                                    store.setActiveSpace(SpaceType.personal),
                              ),
                              _spaceTab(
                                SpaceType.family,
                                'Family',
                                kc,
                                onTap: () =>
                                    store.setActiveSpace(SpaceType.family),
                              ),
                              _spaceTab(
                                SpaceType.trip,
                                'Trips',
                                kc,
                                showDropdownArrow: true,
                                onTap: () {
                                  if (store.trips.isEmpty) {
                                    showCreateTripDialog(context, store);
                                  } else if (store.activeSpace !=
                                      SpaceType.trip) {
                                    store.setActiveSpace(SpaceType.trip);
                                  } else {
                                    _openTripSelector(context);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Smart Entry / Gemini Chat
                  _circleIconButton(
                    icon: store.hasGeminiKey
                        ? Icons.auto_awesome_rounded
                        : Icons.chat_bubble_outline_rounded,
                    color: store.hasGeminiKey ? kc.primary : kc.wa,
                    bg: store.hasGeminiKey ? kc.primarySoft : kc.waSoft,
                    tooltip: 'Smart entry (Gemini / Offline)',
                    onTap: onOpenSmartEntry,
                  ),
                  const SizedBox(width: 4),

                  // Light / Dark Mode Toggle
                  _circleIconButton(
                    icon: Theme.of(context).brightness == Brightness.dark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    color: kc.ink,
                    bg: kc.surfaceTonal,
                    tooltip: 'Toggle theme',
                    onTap: () {
                      store.toggleTheme(MediaQuery.platformBrightnessOf(context));
                    },
                  ),
                ],
              ),
            ),
          ),

          // Dedicated Trip Dropdown Selector Bar when viewing Trip Space
          if (space == SpaceType.trip)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: TripDropdownBar(
                store: store,
                compact: true,
                onTap: () => _openTripSelector(context),
              ),
            ),

          // Scrollable Body with Pull to Refresh
          Expanded(
            child: RepaintBoundary(
              child: RefreshIndicator(
                color: kc.primary,
                backgroundColor: kc.surface,
                onRefresh: () async {
                  HapticFeedback.lightImpact();
                  await Future<void>.delayed(const Duration(milliseconds: 350));
                },
                child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 130),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                children: [
                  // Hero Summary Card
                  TweenAnimationBuilder<double>(
                    key: ValueKey('pulse-$heroPulseTrigger'),
                    tween: Tween<double>(
                      begin: heroPulseTrigger == 0 ? 1.0 : 1.022,
                      end: 1.0,
                    ),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: GlassSurface(
                      useBlur: false,
                      borderRadius: BorderRadius.circular(32),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: kc.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      key: heroAmountKey,
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: OdometerText(
                                          text: formatINR(totalPaise),
                                          style: TextStyle(
                                            fontSize: 40,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -1.3,
                                            color: kc.ink,
                                            height: 1.1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        LiquidTap(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          pressScale: 0.96,
                                          onTap: () =>
                                              showEditSpaceBudget(context, store),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: kc.surfaceTonal,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    'of ${formatINR(budgetPaise)} budget',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: kc.inkMuted,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.edit_rounded,
                                                  size: 13,
                                                  color: kc.primary,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusSoft,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            statusLabel,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: statusColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              LiquidTap(
                                borderRadius: BorderRadius.circular(999),
                                pressScale: 0.94,
                                onTap: () => showEditSpaceBudget(context, store),
                                child: BudgetRing(percent: percent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Divider(height: 1, color: kc.divider),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _statCell(
                                label: 'Today',
                                value: formatINR(todayPaise),
                                valueColor: kc.ink,
                                kc: kc,
                              ),
                              _statCell(
                                label: space == SpaceType.trip
                                    ? 'Per person'
                                    : 'Daily avg',
                                value: formatINR(avgPaise),
                                valueColor: kc.ink,
                                kc: kc,
                              ),
                              _statCell(
                                label: space == SpaceType.trip
                                    ? (tripBalance >= 0
                                        ? 'You get back'
                                        : 'You owe')
                                    : (remainingPaise >= 0
                                        ? 'Remaining'
                                        : 'Over by'),
                                value: space == SpaceType.trip
                                    ? formatINR(tripBalance.abs())
                                    : formatINR(remainingPaise.abs()),
                                valueColor: space == SpaceType.trip
                                    ? (tripBalance >= 0
                                        ? kc.primary
                                        : kc.danger)
                                    : (remainingPaise >= 0
                                        ? kc.primary
                                        : kc.danger),
                                kc: kc,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Category Filter Chips with Liquid Glass Taps
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _filterChip(
                          label: 'All',
                          icon: Icons.auto_awesome_rounded,
                          iconColor: kc.primary,
                          selected: filter == null,
                          onTap: () => store.setCategoryFilter(null),
                          kc: kc,
                        ),
                        ...ExpenseCategory.values.map(
                          (cat) => _filterChip(
                            label: cat.label,
                            icon: cat.icon,
                            iconColor: cat.color,
                            selected: filter == cat,
                            onTap: () => store.setCategoryFilter(
                              filter == cat ? null : cat,
                            ),
                            kc: kc,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'RECENT EXPENSES',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: kc.inkSubtle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Swipe to edit / delete',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: kc.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Grouped-by-Day Solid Expense Rows
                  if (grouped.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: kc.surface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: kc.surfaceBorder),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long_rounded,
                            size: 36,
                            color: kc.inkSubtle,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No expenses here yet',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: kc.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap + to add one, or try Smart Entry above.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: kc.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...grouped.entries.map((entry) {
                      final dayRows = entry.value;
                      final dayTotal = dayRows
                          .where((e) => !e.isSettlement)
                          .fold(0, (s, r) => s + r.amountPaise);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      labels[entry.key] ?? entry.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: kc.ink,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatINR(dayTotal),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: kc.inkMuted,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...dayRows.map(
                              (e) => ExpenseRow(
                                expense: e,
                                highlighted:
                                    e.id == store.highlightedExpenseId,
                                onEdit: () => onEditExpense(e),
                                onDelete: () => onDeleteExpense(e),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _spaceTab(
    SpaceType type,
    String label,
    KhataColors kc, {
    required VoidCallback onTap,
    bool showDropdownArrow = false,
  }) {
    final active = store.activeSpace == type;
    return LiquidTap(
      borderRadius: BorderRadius.circular(999),
      pressScale: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? kc.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? kc.ink : kc.inkMuted,
              ),
            ),
            if (showDropdownArrow) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14,
                color: active ? kc.primary : kc.inkMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required Color color,
    required Color bg,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: LiquidTap(
        borderRadius: BorderRadius.circular(999),
        pressScale: 0.90,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }

  Widget _statCell({
    required String label,
    required String value,
    required Color valueColor,
    required KhataColors kc,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: kc.inkSubtle,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required IconData icon,
    required Color iconColor,
    required bool selected,
    required VoidCallback onTap,
    required KhataColors kc,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: LiquidTap(
        borderRadius: BorderRadius.circular(999),
        pressScale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: selected ? kc.primary : kc.surface,
            borderRadius: BorderRadius.circular(999),
            border: selected ? null : Border.all(color: kc.surfaceBorder),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? kc.primaryFg : iconColor,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? kc.primaryFg : kc.ink,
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
