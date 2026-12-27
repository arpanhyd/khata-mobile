// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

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
import '../widgets/liquid_nav_dock.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/odometer_text.dart';
import '../widgets/spend_pace_sparkline.dart';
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
    final simple = store.simpleMode;
    final istNow = nowIst();
    final totalPaise = store.monthTotalPaise(space);
    final budgetPaise = store.budgetPaiseForSpace(space);
    final todayPaise = store.todayTotalPaise(space);
    final safeLeftPaise = store.safeToSpendPaise(space);
    final isOverBudget = safeLeftPaise < 0;
    final percent = budgetPaise > 0 ? ((totalPaise * 100) ~/ budgetPaise) : 0;

    final daysInMonth = store.daysInMonthIst(referenceIst: istNow);
    final daysLeft = store.daysLeftInMonthIst(referenceIst: istNow);
    final dailySafePaise =
        store.dailySafeSpendPaise(space, referenceIst: istNow);
    final paceDelta = store.paceDeltaPaise(space, referenceIst: istNow);
    final sparkSeries = space == SpaceType.trip
        ? const <int>[]
        : store.cumulativeDailySpendSeries(space, referenceIst: istNow);
    final topCat = store.topCategoryForMonth(space, referenceIst: istNow);

    final tripMemberCount = trip?.members.length ?? 1;
    final perPersonPaise = totalPaise ~/ tripMemberCount;
    final tripBalance =
        space == SpaceType.trip && trip != null
            ? store.selfNetBalancePaise(trip.id)
            : 0;

    final monthLabel = formatIstMonthYear(DateTime.now()).toUpperCase();
    final spaceTag = switch (space) {
      SpaceType.personal => 'PERSONAL · $monthLabel',
      SpaceType.family => 'FAMILY · $monthLabel',
      SpaceType.trip =>
        trip == null ? 'TRIP SPACE' : '${trip.name.toUpperCase()} · TRIP',
    };

    final heroEyebrow = switch (space) {
      SpaceType.trip =>
        isOverBudget ? 'TRIP OVER BUDGET' : 'TRIP LEFT TO SPEND',
      _ => isOverBudget ? 'OVER BUDGET' : 'SAFE TO SPEND',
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
        ? 'OVER'
        : percent >= 80
            ? 'CLOSE'
            : 'ON TRACK';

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
                    style: KhataType.display(
                      fontSize: 22,
                      color: kc.ink,
                      letterSpacing: -0.2,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 3-tab Liquid Glass Space Switcher Pill (Me | Family | Trips ▾)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 186),
                        child: LiquidSpaceSwitcher(
                          activeIndex: space.index,
                          labels: const ['Me', 'Family', 'Trips'],
                          showArrowAt: 2,
                          onTapIndex: (idx) {
                            switch (idx) {
                              case 0:
                                store.setActiveSpace(SpaceType.personal);
                              case 1:
                                store.setActiveSpace(SpaceType.family);
                              case 2:
                                if (store.trips.isEmpty) {
                                  showCreateTripDialog(context, store);
                                } else if (store.activeSpace != SpaceType.trip) {
                                  store.setActiveSpace(SpaceType.trip);
                                } else {
                                  _openTripSelector(context);
                                }
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Smart Entry / Gemini Chat (hidden in Parent Simple Mode)
                  if (!simple) ...[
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
                  ],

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
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  children: [
                    // Subtle Editorial Header Strip + "100% On-Device" Trust Badge
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              spaceTag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KhataType.mono(
                                fontSize: 10.5,
                                color: kc.inkSubtle,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: kc.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: kc.surfaceBorder,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 11.5,
                                  color: kc.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '100% On-Device',
                                  style: KhataType.mono(
                                    fontSize: 9.5,
                                    color: kc.inkMuted,
                                    weight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Hero Bento Card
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
                        borderRadius: BorderRadius.circular(28),
                        padding: const EdgeInsets.fromLTRB(20, 18, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top eyebrow + status pill
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    heroEyebrow,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KhataType.mono(
                                      fontSize: 10.5,
                                      color: isOverBudget
                                          ? kc.danger
                                          : kc.inkMuted,
                                      weight: FontWeight.w700,
                                      letterSpacing: 0.9,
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
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: KhataType.mono(
                                      fontSize: 9.5,
                                      color: statusColor,
                                      weight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Big safe-to-spend odometer + BudgetRing
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        key: heroAmountKey,
                                        alignment: Alignment.centerLeft,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              OdometerText(
                                                text: formatINR(
                                                  safeLeftPaise.abs(),
                                                ),
                                                style: KhataType.amount(
                                                  fontSize: 38,
                                                  color: isOverBudget
                                                      ? kc.danger
                                                      : kc.ink,
                                                  letterSpacing: -1.4,
                                                  height: 1.05,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isOverBudget ? 'over' : 'left',
                                                style: KhataType.display(
                                                  fontSize: 20,
                                                  italic: true,
                                                  color: isOverBudget
                                                      ? kc.danger
                                                      : kc.inkMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      // Tappable spent / budget pill
                                      LiquidTap(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        pressScale: 0.96,
                                        onTap: () =>
                                            showEditSpaceBudget(context, store),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: kc.surfaceTonal,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: kc.surfaceBorder,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  '${formatINR(totalPaise)} spent',
                                                  maxLines: 1,
                                                  style: KhataType.ui(
                                                    fontSize: 11.5,
                                                    weight: FontWeight.w700,
                                                    color: kc.ink,
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                                  child: Text(
                                                    '·',
                                                    style: TextStyle(
                                                      color: kc.inkSubtle,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  'of ${formatINR(budgetPaise)} budget',
                                                  maxLines: 1,
                                                  style: KhataType.ui(
                                                    fontSize: 11.5,
                                                    weight: FontWeight.w600,
                                                    color: kc.inkMuted,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.edit_rounded,
                                                  size: 12,
                                                  color: kc.primary,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                LiquidTap(
                                  borderRadius: BorderRadius.circular(999),
                                  pressScale: 0.94,
                                  onTap: () =>
                                      showEditSpaceBudget(context, store),
                                  child: BudgetRing(percent: percent),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Minimalist CustomPainter Spend-Pace Sparkline (Me & Family)
                            if (space != SpaceType.trip)
                              SpendPaceSparkline(
                                dailyCumulativePaise: sparkSeries,
                                budgetPaise: budgetPaise,
                                totalDaysInMonth: daysInMonth,
                                accentColor: statusColor,
                              )
                            else ...[
                              Divider(height: 1, color: kc.divider),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _statCell(
                                    label: 'TODAY',
                                    value: formatINR(todayPaise),
                                    valueColor: kc.ink,
                                    kc: kc,
                                  ),
                                  _statCell(
                                    label: 'FRIENDS',
                                    value: '$tripMemberCount people',
                                    valueColor: kc.ink,
                                    kc: kc,
                                  ),
                                  _statCell(
                                    label: 'TRIP SPEND',
                                    value: formatINR(totalPaise),
                                    valueColor: kc.primary,
                                    kc: kc,
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Two Compact Bento Cards Underneath: Daily Safe Spend + Quick Insights
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _bentoCard(
                              kc: kc,
                              icon: space == SpaceType.trip
                                  ? Icons.group_outlined
                                  : Icons.calendar_today_rounded,
                              iconColor: kc.primary,
                              eyebrow: space == SpaceType.trip
                                  ? 'PER PERSON'
                                  : 'DAILY SAFE SPEND',
                              headline: space == SpaceType.trip
                                  ? formatINR(perPersonPaise)
                                  : isOverBudget
                                      ? '₹0/day'
                                      : '${formatINR(dailySafePaise)}/day',
                              subline: space == SpaceType.trip
                                  ? 'Equal across $tripMemberCount'
                                  : isOverBudget
                                      ? 'Pause non-essentials'
                                      : '$daysLeft ${daysLeft == 1 ? 'day' : 'days'} left in month',
                              onTap: space == SpaceType.trip
                                  ? null
                                  : () => showEditSpaceBudget(context, store),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildInsightBento(
                              kc: kc,
                              space: space,
                              tripBalance: tripBalance,
                              todayPaise: todayPaise,
                              paceDelta: paceDelta,
                              totalPaise: totalPaise,
                              topCat: topCat,
                            ),
                          ),
                        ],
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
                              style: KhataType.mono(
                                fontSize: 10.5,
                                color: kc.inkSubtle,
                                weight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            simple ? 'Tap to edit' : 'Swipe to edit / delete',
                            style: KhataType.ui(
                              fontSize: 11,
                              weight: FontWeight.w500,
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
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: kc.surfaceBorder),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              size: 34,
                              color: kc.inkSubtle,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No expenses here yet',
                              style: KhataType.ui(
                                fontSize: 14.5,
                                weight: FontWeight.w700,
                                color: kc.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              simple
                                  ? 'Tap the + button below to record an expense.'
                                  : 'Tap + to add one, or try Smart Entry above.',
                              textAlign: TextAlign.center,
                              style: KhataType.ui(
                                fontSize: 12.5,
                                weight: FontWeight.w500,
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
                                        (labels[entry.key] ?? entry.key)
                                            .toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: KhataType.mono(
                                          fontSize: 11,
                                          weight: FontWeight.w700,
                                          letterSpacing: 0.7,
                                          color: kc.inkMuted,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatINR(dayTotal),
                                      style: KhataType.amount(
                                        fontSize: 12.5,
                                        weight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                        color: kc.inkMuted,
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

  Widget _buildInsightBento({
    required KhataColors kc,
    required SpaceType space,
    required int tripBalance,
    required int todayPaise,
    required int paceDelta,
    required int totalPaise,
    required ({ExpenseCategory category, int totalPaise})? topCat,
  }) {
    if (space == SpaceType.trip) {
      final isOwed = tripBalance >= 0;
      return _bentoCard(
        kc: kc,
        icon: isOwed ? Icons.call_received_rounded : Icons.call_made_rounded,
        iconColor: isOwed ? kc.primary : kc.danger,
        eyebrow: isOwed ? 'YOU GET BACK' : 'YOU OWE',
        headline: formatINR(tripBalance.abs()),
        headlineColor: isOwed ? kc.primary : kc.danger,
        subline: tripBalance == 0 ? 'All settled up' : 'Tap Trips to settle',
      );
    }

    if (totalPaise == 0) {
      return _bentoCard(
        kc: kc,
        icon: Icons.auto_graph_rounded,
        iconColor: kc.primary,
        eyebrow: 'QUICK INSIGHTS',
        headline: 'Fresh slate',
        subline: 'Add 1st spend to track pace',
      );
    }

    if (topCat != null) {
      final pct = totalPaise > 0 ? (topCat.totalPaise * 100) ~/ totalPaise : 0;
      final paceNote = paceDelta >= 0
          ? '${formatINR(paceDelta)} under pace'
          : '${formatINR(paceDelta.abs())} over pace';
      return _bentoCard(
        kc: kc,
        icon: topCat.category.icon,
        iconColor: topCat.category.color,
        eyebrow: 'TOP · ${topCat.category.label.toUpperCase()} ($pct%)',
        headline: formatINR(topCat.totalPaise),
        subline: todayPaise > 0
            ? 'Today ${formatINR(todayPaise)} · $paceNote'
            : paceNote,
      );
    }

    return _bentoCard(
      kc: kc,
      icon: paceDelta >= 0
          ? Icons.trending_down_rounded
          : Icons.trending_up_rounded,
      iconColor: paceDelta >= 0 ? kc.primary : kc.warm,
      eyebrow: 'QUICK INSIGHTS',
      headline: paceDelta >= 0 ? 'On pace' : 'Fast pace',
      subline: 'Today: ${formatINR(todayPaise)}',
    );
  }

  Widget _bentoCard({
    required KhataColors kc,
    required IconData icon,
    required Color iconColor,
    required String eyebrow,
    required String headline,
    Color? headlineColor,
    required String subline,
    VoidCallback? onTap,
  }) {
    final content = Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: kc.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kc.surfaceBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 13.5, color: iconColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KhataType.mono(
                    fontSize: 9.5,
                    color: kc.inkSubtle,
                    weight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              headline,
              maxLines: 1,
              style: KhataType.amount(
                fontSize: 19,
                weight: FontWeight.w800,
                letterSpacing: -0.5,
                color: headlineColor ?? kc.ink,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KhataType.ui(
              fontSize: 11,
              weight: FontWeight.w500,
              color: kc.inkMuted,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return LiquidTap(
      borderRadius: BorderRadius.circular(22),
      pressScale: 0.97,
      onTap: onTap,
      child: content,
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
            style: KhataType.mono(
              fontSize: 9.5,
              weight: FontWeight.w600,
              letterSpacing: 0.6,
              color: kc.inkSubtle,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KhataType.amount(
              fontSize: 14,
              weight: FontWeight.w800,
              letterSpacing: -0.2,
              color: valueColor,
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
                  style: KhataType.ui(
                    fontSize: 12.5,
                    weight: FontWeight.w700,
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
