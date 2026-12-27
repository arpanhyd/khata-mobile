// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/auto_capture_service.dart';
import '../services/gemini_brain.dart';
import '../services/notification_service.dart';
import '../services/sms_tx_parser.dart';
import 'seed_data.dart';

class _DeletedRecord {
  const _DeletedRecord(this.expense, this.index);
  final Expense expense;
  final int index;
}

class KhataStore extends ChangeNotifier {
  static const _kStorageKey = 'khata_mobile_state_v1';
  static const _kGeminiKeyStorageKey = 'khata_gemini_api_key_v1';
  static const Set<String> _kLegacySampleExpenseIds = {
    'p-1', 'p-2', 'p-3', 'p-4', 'p-5', 'p-6', 'p-7', 'p-8', 'p-9', 'p-10', 'p-11',
    'f-1', 'f-2', 'f-3', 'f-4', 'f-5', 'f-6',
    'g-1', 'g-2', 'g-3', 'g-4',
  };

  KhataStore({
    NotificationDispatchFn? notificationDispatcher,
  }) : _notificationDispatcher = notificationDispatcher;

  final NotificationDispatchFn? _notificationDispatcher;
  SharedPreferences? _prefs;
  bool _loaded = false;
  Future<void> _persistChain = Future<void>.value();

  String _geminiApiKey = '';
  bool _cleanedLegacySeed = false;
  bool _autoNotifEnabled = false;
  bool _autoSmsEnabled = false;
  bool _autoGeminiUnknownEnabled = false;
  bool _notifUpdatesEnabled = true;
  bool _notifBudgetsEnabled = true;
  bool _notifAutoLogEnabled = true;
  bool _notifDailyRecapEnabled = true;
  bool _askedNotifPermission = false;
  bool _simpleMode = false;
  List<String> _sentBudgetAlertKeys = [];
  List<String> _autoDedupTokens = [];
  final Set<String> _inflightAutoTokens = {};
  ThemeMode _themeMode = ThemeMode.system;
  KhataThemePalette _themePalette = KhataThemePalette.emerald;
  int _personalBudgetPaise = 2500000; // ₹25,000
  Map<ExpenseCategory, int> _familyBudgetsPaise = seedFamilyBudgets();
  List<String> _familyMembers = seedFamilyMembers();
  List<Trip> _trips = [];
  List<Expense> _expenses = [];

  SpaceType _activeSpace = SpaceType.personal;
  String? _activeTripId;
  ExpenseCategory? _activeCategoryFilter;
  String? _highlightedExpenseId;
  String? _lastTouchedExpenseId;
  PendingSmartDraft? _pendingDraft;
  final List<_DeletedRecord> _undoStack = [];

  bool get loaded => _loaded;
  String get geminiApiKey => _geminiApiKey;
  bool get hasGeminiKey => _geminiApiKey.trim().isNotEmpty;
  bool get autoNotifEnabled => _autoNotifEnabled;
  bool get autoSmsEnabled => _autoSmsEnabled;
  bool get autoGeminiUnknownEnabled => _autoGeminiUnknownEnabled;
  bool get notifUpdatesEnabled => _notifUpdatesEnabled;
  bool get notifBudgetsEnabled => _notifBudgetsEnabled;
  bool get notifAutoLogEnabled => _notifAutoLogEnabled;
  bool get notifDailyRecapEnabled => _notifDailyRecapEnabled;
  bool get askedNotifPermission => _askedNotifPermission;
  bool get simpleMode => _simpleMode;
  ThemeMode get themeMode => _themeMode;
  KhataThemePalette get themePalette => _themePalette;
  int get personalBudgetPaise => _personalBudgetPaise;
  Map<ExpenseCategory, int> get familyBudgetsPaise =>
      Map.unmodifiable(_familyBudgetsPaise);
  int get familyTotalBudgetPaise =>
      _familyBudgetsPaise.values.fold(0, (a, b) => a + b);
  List<String> get familyMembers => List.unmodifiable(_familyMembers);
  List<Trip> get trips => List.unmodifiable(_trips);
  List<Expense> get allExpenses => List.unmodifiable(_expenses);

  SpaceType get activeSpace => _activeSpace;
  String? get activeTripId => _activeTripId ?? _trips.firstOrNull?.id;
  ExpenseCategory? get activeCategoryFilter => _activeCategoryFilter;
  String? get highlightedExpenseId => _highlightedExpenseId;
  String? get lastTouchedExpenseId => _lastTouchedExpenseId;
  PendingSmartDraft? get pendingDraft => _pendingDraft;
  bool get canUndoDelete => _undoStack.isNotEmpty;

  Trip? get activeTrip {
    final id = activeTripId;
    if (id == null) return null;
    return _trips.where((t) => t.id == id).firstOrNull ?? _trips.firstOrNull;
  }

  Trip? tripById(String? id) {
    if (id == null) return null;
    return _trips.where((t) => t.id == id).firstOrNull;
  }

  Expense? expenseById(String? id) {
    if (id == null) return null;
    return _expenses.where((e) => e.id == id).firstOrNull;
  }

  void _sortExpenses() {
    _expenses.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
  }

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _geminiApiKey = (_prefs?.getString(_kGeminiKeyStorageKey) ?? '').trim();
      final raw = _prefs?.getString(_kStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final modeStr = json['themeMode'] as String?;
        _themeMode = switch (modeStr) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
        _themePalette =
            KhataThemePalette.fromName(json['themePalette'] as String?);
        _personalBudgetPaise =
            (json['personalBudgetPaise'] as int?) ?? 2500000;
        final rawFamilyBudgets =
            json['familyBudgetsPaise'] as Map<String, dynamic>?;
        if (rawFamilyBudgets != null) {
          _familyBudgetsPaise = {
            for (final e in rawFamilyBudgets.entries)
              ExpenseCategory.fromName(e.key): (e.value as num).toInt(),
          };
        }
        final rawFamilyMembers = json['familyMembers'] as List<dynamic>?;
        if (rawFamilyMembers != null && rawFamilyMembers.isNotEmpty) {
          _familyMembers = rawFamilyMembers.map((e) => e.toString()).toList();
        }
        final rawTrips = json['trips'] as List<dynamic>?;
        if (rawTrips != null) {
          _trips = rawTrips
              .map((e) => Trip.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        final rawExpenses = json['expenses'] as List<dynamic>?;
        if (rawExpenses != null) {
          _expenses = rawExpenses
              .map((e) => Expense.fromJson(e as Map<String, dynamic>))
              .toList();
          _sortExpenses();
        }
        _autoNotifEnabled = (json['autoNotifEnabled'] as bool?) ?? false;
        _autoSmsEnabled = (json['autoSmsEnabled'] as bool?) ?? false;
        _autoGeminiUnknownEnabled =
            (json['autoGeminiUnknownEnabled'] as bool?) ?? false;
        _notifUpdatesEnabled = (json['notifUpdatesEnabled'] as bool?) ?? true;
        _notifBudgetsEnabled = (json['notifBudgetsEnabled'] as bool?) ?? true;
        _notifAutoLogEnabled = (json['notifAutoLogEnabled'] as bool?) ?? true;
        _notifDailyRecapEnabled =
            (json['notifDailyRecapEnabled'] as bool?) ?? true;
        _askedNotifPermission =
            (json['askedNotifPermission'] as bool?) ?? false;
        _simpleMode = (json['simpleMode'] as bool?) ?? false;
        _cleanedLegacySeed = (json['cleanedLegacySeed'] as bool?) ?? false;
        final rawAlerts = json['sentBudgetAlertKeys'] as List<dynamic>?;
        if (rawAlerts != null) {
          _sentBudgetAlertKeys = rawAlerts.map((e) => e.toString()).toList();
        }
        final rawDedup = json['autoDedupTokens'] as List<dynamic>?;
        if (rawDedup != null) {
          _autoDedupTokens = rawDedup.map((e) => e.toString()).toList();
        }

        // One-time cleanup if user upgraded over v1.0–v1.2.0 which persisted sample entries
        if (!_cleanedLegacySeed) {
          _expenses.removeWhere((e) => _kLegacySampleExpenseIds.contains(e.id));
          final hasOnlySeedGoaExpenses = _expenses
              .where((e) => e.tripId == 'trip-goa')
              .isEmpty;
          if (hasOnlySeedGoaExpenses) {
            _trips.removeWhere(
              (t) => t.id == 'trip-goa' && t.inviteCode == 'KHATA-GOA26',
            );
          }
          _cleanedLegacySeed = true;
          _persist();
        }

        _activeTripId = _trips.firstOrNull?.id;
        if (_activeSpace == SpaceType.trip && _trips.isEmpty) {
          _activeSpace = SpaceType.personal;
        }
      } else {
        _cleanedLegacySeed = true;
      }
    } catch (_) {
      // Fallback cleanly to empty ledger if storage is unavailable/corrupted
    }
    _loaded = true;
    notifyListeners();

    // Sync native config without delaying first frame
    AutoCaptureService.setConfig(
      smsEnabled: _autoSmsEnabled,
      notifEnabled: _autoNotifEnabled,
    );
    NotificationService.setConfig(
      updatesEnabled: _notifUpdatesEnabled,
      budgetsEnabled: _notifBudgetsEnabled,
      autoLogNotifEnabled: _notifAutoLogEnabled,
      dailyRecapEnabled: _notifDailyRecapEnabled,
    );
    _syncDailySnapshotOnly();
  }

  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    final prefs = _prefs;
    if (prefs != null) {
      if (_geminiApiKey.isEmpty) {
        await prefs.remove(_kGeminiKeyStorageKey);
      } else {
        await prefs.setString(_kGeminiKeyStorageKey, _geminiApiKey);
      }
    }
    notifyListeners();
  }

  Future<void> _persist() {
    final prefs = _prefs;
    if (prefs == null) return Future<void>.value();
    final snapshot = jsonEncode({
      'themeMode': _themeMode.name,
      'themePalette': _themePalette.name,
      'personalBudgetPaise': _personalBudgetPaise,
      'familyBudgetsPaise': {
        for (final e in _familyBudgetsPaise.entries) e.key.name: e.value,
      },
      'familyMembers': List<String>.from(_familyMembers),
      'trips': _trips.map((t) => t.toJson()).toList(),
      'expenses': _expenses.map((e) => e.toJson()).toList(),
      'cleanedLegacySeed': _cleanedLegacySeed,
      'autoNotifEnabled': _autoNotifEnabled,
      'autoSmsEnabled': _autoSmsEnabled,
      'autoGeminiUnknownEnabled': _autoGeminiUnknownEnabled,
      'notifUpdatesEnabled': _notifUpdatesEnabled,
      'notifBudgetsEnabled': _notifBudgetsEnabled,
      'notifAutoLogEnabled': _notifAutoLogEnabled,
      'notifDailyRecapEnabled': _notifDailyRecapEnabled,
      'askedNotifPermission': _askedNotifPermission,
      'simpleMode': _simpleMode,
      'sentBudgetAlertKeys': List<String>.from(_sentBudgetAlertKeys),
      'autoDedupTokens': List<String>.from(_autoDedupTokens),
    });
    _persistChain = _persistChain.then((_) async {
      await prefs.setString(_kStorageKey, snapshot);
    }).catchError((_) {});
    return _persistChain;
  }

  // ---- Navigation & Filters ----

  void setActiveSpace(SpaceType space, {String? tripId}) {
    _activeSpace = space;
    if (tripId != null) _activeTripId = tripId;
    _activeCategoryFilter = null;
    notifyListeners();
  }

  void setActiveTrip(String tripId) {
    _activeTripId = tripId;
    _activeSpace = SpaceType.trip;
    _activeCategoryFilter = null;
    notifyListeners();
  }

  void setCategoryFilter(ExpenseCategory? category) {
    _activeCategoryFilter = category;
    notifyListeners();
  }

  void toggleTheme(Brightness currentPlatformBrightness) {
    final currentlyDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            currentPlatformBrightness == Brightness.dark);
    _themeMode = currentlyDark ? ThemeMode.light : ThemeMode.dark;
    _persist();
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _persist();
    notifyListeners();
  }

  void setThemePalette(KhataThemePalette palette) {
    _themePalette = palette;
    _persist();
    notifyListeners();
  }

  void setSimpleMode(bool value) {
    if (_simpleMode == value) return;
    _simpleMode = value;
    _persist();
    notifyListeners();
  }

  void setPendingDraft(PendingSmartDraft? draft) {
    _pendingDraft = draft;
    notifyListeners();
  }

  // ---- Expense Queries (all exact integer paise, IST) ----

  List<Expense> expensesForSpace(SpaceType space, {String? tripId}) {
    return _expenses.where((e) {
      if (space == SpaceType.trip) {
        final target = tripId ?? activeTripId;
        return e.space == SpaceType.trip && e.tripId == target;
      }
      return e.space == space;
    }).toList();
  }

  int monthTotalPaise(SpaceType space, {String? tripId}) {
    final now = DateTime.now().toUtc();
    return expensesForSpace(space, tripId: tripId)
        .where((e) => !e.isSettlement)
        .where((e) => space == SpaceType.trip || isSameIstMonth(e.createdAtUtc, now))
        .fold(0, (sum, e) => sum + e.amountPaise);
  }

  int todayTotalPaise(SpaceType space, {String? tripId}) {
    final todayKey = istDayKey(DateTime.now().toUtc());
    return expensesForSpace(space, tripId: tripId)
        .where((e) => !e.isSettlement && istDayKey(e.createdAtUtc) == todayKey)
        .fold(0, (sum, e) => sum + e.amountPaise);
  }

  int categoryMonthTotalPaise(
    ExpenseCategory category, {
    SpaceType? space,
  }) {
    final now = DateTime.now().toUtc();
    return _expenses
        .where((e) => !e.isSettlement && e.category == category)
        .where((e) => space == null || e.space == space)
        .where((e) => isSameIstMonth(e.createdAtUtc, now))
        .fold(0, (sum, e) => sum + e.amountPaise);
  }

  int budgetPaiseForSpace(SpaceType space, {String? tripId}) {
    switch (space) {
      case SpaceType.personal:
        return _personalBudgetPaise;
      case SpaceType.family:
        return familyTotalBudgetPaise;
      case SpaceType.trip:
        return tripById(tripId ?? activeTripId)?.budgetPaise ?? 2000000;
    }
  }

  /// Total calendar days in the given IST month (defaults to current IST month).
  int daysInMonthIst({DateTime? referenceIst}) {
    final ist = referenceIst ?? nowIst();
    return DateTime.utc(ist.year, ist.month + 1, 0).day;
  }

  /// Days remaining in the current IST month, inclusive of today (minimum 1).
  int daysLeftInMonthIst({DateTime? referenceIst}) {
    final ist = referenceIst ?? nowIst();
    final total = daysInMonthIst(referenceIst: ist);
    return (total - ist.day + 1).clamp(1, total);
  }

  /// Budget minus spend in exact integer paise (negative when over budget).
  int safeToSpendPaise(SpaceType space, {String? tripId}) {
    return budgetPaiseForSpace(space, tripId: tripId) -
        monthTotalPaise(space, tripId: tripId);
  }

  /// Exact integer paise safe to spend per remaining day in the IST month.
  /// Returns 0 when already over budget.
  int dailySafeSpendPaise(
    SpaceType space, {
    String? tripId,
    DateTime? referenceIst,
  }) {
    final remaining = safeToSpendPaise(space, tripId: tripId);
    if (remaining <= 0) return 0;
    return remaining ~/ daysLeftInMonthIst(referenceIst: referenceIst);
  }

  /// Positive if spending is below ideal linear pace today, negative if ahead.
  int paceDeltaPaise(
    SpaceType space, {
    String? tripId,
    DateTime? referenceIst,
  }) {
    final ist = referenceIst ?? nowIst();
    final totalDays = daysInMonthIst(referenceIst: ist);
    final budget = budgetPaiseForSpace(space, tripId: tripId);
    if (budget <= 0) return 0;
    final idealSoFar = (budget * ist.day.clamp(1, totalDays)) ~/ totalDays;
    return idealSoFar - monthTotalPaise(space, tripId: tripId);
  }

  /// Cumulative spend (integer paise) from day 1 through [referenceIst.day].
  /// Settlements are excluded so spend pace matches hero totals.
  List<int> cumulativeDailySpendSeries(
    SpaceType space, {
    String? tripId,
    DateTime? referenceIst,
  }) {
    final ist = referenceIst ?? nowIst();
    final totalDays = daysInMonthIst(referenceIst: ist);
    final currentDay = ist.day.clamp(1, totalDays);
    final dailyTotals = List<int>.filled(currentDay, 0);

    for (final e in expensesForSpace(space, tripId: tripId)) {
      if (e.isSettlement) continue;
      final eIst = toIst(e.createdAtUtc);
      if (eIst.year != ist.year || eIst.month != ist.month) continue;
      final idx = eIst.day - 1;
      if (idx >= 0 && idx < currentDay) {
        dailyTotals[idx] += e.amountPaise;
      }
    }

    var running = 0;
    final cumulative = List<int>.filled(currentDay, 0);
    for (var i = 0; i < currentDay; i++) {
      running += dailyTotals[i];
      cumulative[i] = running;
    }
    return cumulative;
  }

  /// Highest spending category for the current IST month (or full trip).
  ({ExpenseCategory category, int totalPaise})? topCategoryForMonth(
    SpaceType space, {
    String? tripId,
    DateTime? referenceIst,
  }) {
    final ist = referenceIst ?? nowIst();
    final totals = <ExpenseCategory, int>{};
    for (final e in expensesForSpace(space, tripId: tripId)) {
      if (e.isSettlement) continue;
      if (space != SpaceType.trip) {
        final eIst = toIst(e.createdAtUtc);
        if (eIst.year != ist.year || eIst.month != ist.month) continue;
      }
      totals[e.category] = (totals[e.category] ?? 0) + e.amountPaise;
    }
    if (totals.isEmpty) return null;
    MapEntry<ExpenseCategory, int>? best;
    for (final entry in totals.entries) {
      if (best == null || entry.value > best.value) {
        best = entry;
      }
    }
    if (best == null || best.value <= 0) return null;
    return (category: best.key, totalPaise: best.value);
  }

  // ---- Trip Balances & Settlements (integer paise exact) ----

  Map<String, int> computeTripBalances(String tripId) {
    final trip = tripById(tripId);
    if (trip == null) return {};
    final balances = <String, int>{
      for (final m in trip.members) m.id: 0,
    };

    final tripItems = expensesForSpace(SpaceType.trip, tripId: tripId);
    for (final e in tripItems) {
      final payerId = e.payerMemberId;
      if (payerId == null || !balances.containsKey(payerId)) continue;

      // Payer is credited total amount paid
      balances[payerId] = (balances[payerId] ?? 0) + e.amountPaise;

      // Each participant is debited their exact share
      for (final split in e.splits.entries) {
        if (balances.containsKey(split.key)) {
          balances[split.key] = (balances[split.key] ?? 0) - split.value;
        }
      }
    }
    return balances;
  }

  int selfNetBalancePaise(String tripId) {
    final trip = tripById(tripId);
    if (trip == null) return 0;
    final self = trip.members.where((m) => m.isSelf).firstOrNull;
    if (self == null) return 0;
    return computeTripBalances(tripId)[self.id] ?? 0;
  }

  List<SettlementTransfer> tripSettlements(String tripId) {
    return computeMinimalSettlements(computeTripBalances(tripId));
  }

  // ---- Expense Mutations ----

  Expense addExpense(Expense expense, {bool highlight = true}) {
    _expenses.insert(0, expense);
    _sortExpenses();
    _lastTouchedExpenseId = expense.id;
    if (highlight) {
      _highlightedExpenseId = expense.id;
      Future<void>.delayed(const Duration(milliseconds: 1300), () {
        if (_highlightedExpenseId == expense.id) {
          _highlightedExpenseId = null;
          notifyListeners();
        }
      });
    }
    if (_activeCategoryFilter != null &&
        _activeCategoryFilter != expense.category) {
      _activeCategoryFilter = null;
    }
    _persist();
    _syncNotificationsAndCheckBudgets(touchedExpense: expense);
    notifyListeners();
    return expense;
  }

  void updateExpense(Expense updated) {
    final idx = _expenses.indexWhere((e) => e.id == updated.id);
    if (idx == -1) return;
    _expenses[idx] = updated;
    _sortExpenses();
    _lastTouchedExpenseId = updated.id;
    _highlightedExpenseId = updated.id;
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (_highlightedExpenseId == updated.id) {
        _highlightedExpenseId = null;
        notifyListeners();
      }
    });
    _persist();
    _syncNotificationsAndCheckBudgets(touchedExpense: updated);
    notifyListeners();
  }

  Expense? deleteExpense(String id) {
    final idx = _expenses.indexWhere((e) => e.id == id);
    if (idx == -1) return null;
    final removed = _expenses.removeAt(idx);
    _undoStack.add(_DeletedRecord(removed, idx));
    _persist();
    _syncDailySnapshotOnly();
    notifyListeners();
    return removed;
  }

  Expense? undoDelete() {
    if (_undoStack.isEmpty) return null;
    final rec = _undoStack.removeLast();
    final insertAt = rec.index.clamp(0, _expenses.length);
    _expenses.insert(insertAt, rec.expense);
    _sortExpenses();
    _highlightedExpenseId = rec.expense.id;
    _lastTouchedExpenseId = rec.expense.id;
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (_highlightedExpenseId == rec.expense.id) {
        _highlightedExpenseId = null;
        notifyListeners();
      }
    });
    _persist();
    notifyListeners();
    return rec.expense;
  }

  void recordSettlement({
    required String tripId,
    required String fromMemberId,
    required String toMemberId,
    required int amountPaise,
  }) {
    final trip = tripById(tripId);
    if (trip == null || amountPaise <= 0) return;
    final fromName = trip.memberName(fromMemberId);
    final toName = trip.memberName(toMemberId);
    addExpense(
      Expense(
        id: 'settle-${DateTime.now().microsecondsSinceEpoch}',
        space: SpaceType.trip,
        tripId: tripId,
        title: 'Settled: $fromName → $toName',
        category: ExpenseCategory.bills,
        amountPaise: amountPaise,
        payerName: fromName,
        payerMemberId: fromMemberId,
        createdAtUtc: DateTime.now().toUtc(),
        isSettlement: true,
        splits: {toMemberId: amountPaise},
      ),
      highlight: true,
    );
  }

  // ---- Budgets & Family ----

  void updatePersonalBudget(int paise) {
    if (paise <= 0) return;
    _personalBudgetPaise = paise;
    _persist();
    notifyListeners();
  }

  void updateFamilyCategoryBudget(ExpenseCategory category, int paise) {
    if (paise <= 0) return;
    _familyBudgetsPaise = {..._familyBudgetsPaise, category: paise};
    _persist();
    notifyListeners();
  }

  void updateFamilyTotalBudget(int totalPaise) {
    if (totalPaise <= 0) return;
    final oldMap = {
      for (final c in ExpenseCategory.values)
        c.name: _familyBudgetsPaise[c] ?? 500000,
    };
    final scaled = scaleSplitsProportionally(totalPaise, oldMap);
    _familyBudgetsPaise = {
      for (final c in ExpenseCategory.values) c: scaled[c.name] ?? 0,
    };
    _persist();
    notifyListeners();
  }

  void addFamilyMember(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (_familyMembers.any((m) => m.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _familyMembers = [..._familyMembers, clean];
    _persist();
    notifyListeners();
  }

  // ---- Trips & Friends ----

  Trip createTrip({
    required String name,
    required int budgetPaise,
    List<String> friendNames = const [],
  }) {
    final id = 'trip-${DateTime.now().microsecondsSinceEpoch}';
    final codeSuffix = name
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '')
        .padRight(4, 'X')
        .substring(0, 4);
    final cleanFriends = friendNames
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final members = <TripMember>[
      const TripMember(id: 'm-you', name: 'You', isSelf: true),
      for (var i = 0; i < cleanFriends.length; i++)
        TripMember(
          id: 'm-$id-$i',
          name: cleanFriends[i],
        ),
    ];
    final trip = Trip(
      id: id,
      name: name.trim(),
      inviteCode: 'KHATA-$codeSuffix',
      budgetPaise: budgetPaise > 0 ? budgetPaise : 2000000,
      members: members,
      createdAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    _trips = [trip, ..._trips];
    _activeTripId = trip.id;
    _persist();
    notifyListeners();
    return trip;
  }

  TripMember? addTripFriend(
    String tripId, {
    required String name,
    String upiId = '',
  }) {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return null;
    final trip = _trips[idx];
    final existing = trip.members
        .where((m) => m.name.toLowerCase() == clean.toLowerCase())
        .firstOrNull;
    if (existing != null) return existing;

    final member = TripMember(
      id: 'm-${DateTime.now().microsecondsSinceEpoch}',
      name: clean,
      upiId: upiId.trim(),
    );
    _trips[idx] = trip.copyWith(members: [...trip.members, member]);
    _persist();
    notifyListeners();
    return member;
  }

  void updateTripFriendUpi(String tripId, String memberId, String upiId) {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return;
    final trip = _trips[idx];
    final updatedMembers = trip.members
        .map((m) => m.id == memberId ? m.copyWith(upiId: upiId.trim()) : m)
        .toList();
    _trips[idx] = trip.copyWith(members: updatedMembers);
    _persist();
    notifyListeners();
  }

  void updateTrip(String tripId, {String? name, int? budgetPaise}) {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return;
    final trip = _trips[idx];
    final cleanName = name?.trim();
    _trips[idx] = trip.copyWith(
      name: (cleanName != null && cleanName.isNotEmpty) ? cleanName : trip.name,
      budgetPaise: (budgetPaise != null && budgetPaise > 0)
          ? budgetPaise
          : trip.budgetPaise,
    );
    _persist();
    notifyListeners();
  }

  int deleteTrip(String tripId) {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return 0;

    final removedCount =
        _expenses.where((e) => e.tripId == tripId).length;
    _trips = _trips.where((t) => t.id != tripId).toList();
    _expenses = _expenses.where((e) => e.tripId != tripId).toList();
    _undoStack.removeWhere((rec) => rec.expense.tripId == tripId);
    if (_pendingDraft?.tripId == tripId) {
      _pendingDraft = null;
    }

    if (_activeTripId == tripId) {
      _activeTripId = _trips.firstOrNull?.id;
    }
    if (_trips.isEmpty && _activeSpace == SpaceType.trip) {
      _activeSpace = SpaceType.personal;
    }

    _persist();
    notifyListeners();
    return removedCount;
  }

  // ---- Export / Reset ----

  String exportCsv() {
    final buf = StringBuffer()
      ..writeln('Date(IST),Time(IST),Space,Title,Category,Amount(INR),Payer,Source');
    for (final e in _expenses) {
      final ist = toIst(e.createdAtUtc);
      final date =
          '${ist.year}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';
      final time = formatIstTime(e.createdAtUtc);
      final safeTitle = e.title.replaceAll(',', ' ');
      buf.writeln(
        '$date,$time,${e.space.label},$safeTitle,${e.category.label},${(e.amountPaise / 100).toStringAsFixed(2)},${e.payerName},${e.source.name}',
      );
    }
    return buf.toString();
  }

  void clearAllExpenses() {
    _expenses = [];
    _autoDedupTokens.clear();
    _undoStack.clear();
    _pendingDraft = null;
    _persist();
    notifyListeners();
  }

  // ---- Auto-Capture (SMS & UPI Notifications) ----

  Future<void> setAutoCaptureConfig({
    bool? notifEnabled,
    bool? smsEnabled,
    bool? geminiUnknownEnabled,
  }) async {
    if (notifEnabled != null) _autoNotifEnabled = notifEnabled;
    if (smsEnabled != null) _autoSmsEnabled = smsEnabled;
    if (geminiUnknownEnabled != null) {
      _autoGeminiUnknownEnabled = geminiUnknownEnabled;
    }
    await AutoCaptureService.setConfig(
      smsEnabled: _autoSmsEnabled,
      notifEnabled: _autoNotifEnabled,
    );
    await _persist();
    notifyListeners();
  }

  List<String> _dedupKeysFor(ParsedAutoExpense parsed) {
    final bucket = parsed.createdAtUtc.millisecondsSinceEpoch ~/ 120000;
    return [
      if (parsed.utr != null && parsed.utr!.isNotEmpty)
        'utr:${parsed.utr!.toLowerCase()}',
      'amt:${parsed.amountPaise}:$bucket',
    ];
  }

  bool _isDuplicateAutoExpense(ParsedAutoExpense parsed) {
    final bucket = parsed.createdAtUtc.millisecondsSinceEpoch ~/ 120000;
    final checks = <String>[
      if (parsed.utr != null && parsed.utr!.isNotEmpty)
        'utr:${parsed.utr!.toLowerCase()}',
      'amt:${parsed.amountPaise}:${bucket - 1}',
      'amt:${parsed.amountPaise}:$bucket',
      'amt:${parsed.amountPaise}:${bucket + 1}',
    ];
    for (final k in checks) {
      if (_autoDedupTokens.contains(k) || _inflightAutoTokens.contains(k)) {
        return true;
      }
    }
    return false;
  }

  Future<Expense?> ingestAutoCaptureEvent(
    AutoCaptureRawEvent event, {
    GeminiPostFn? geminiHttpPost,
  }) async {
    final parsed = SmsTxParser.parse(event);
    if (parsed == null) return null;
    if (_isDuplicateAutoExpense(parsed)) return null;

    final keys = _dedupKeysFor(parsed);
    _inflightAutoTokens.addAll(keys);

    try {
      var category = parsed.category;
      var title = parsed.title;

      if (!parsed.categoryMatchedByRule &&
          _autoGeminiUnknownEnabled &&
          hasGeminiKey) {
        final ai = await SmsTxParser.categorizeUnknownMerchantWithGemini(
          merchantTitle: title,
          apiKey: _geminiApiKey,
          httpPost: geminiHttpPost,
        );
        if (ai != null) {
          category = ai.category;
          title = ai.title;
        }
      }

      // Re-check persisted tokens in case another event committed mid-await
      if (keys.any(_autoDedupTokens.contains)) {
        return null;
      }

      _autoDedupTokens.addAll(keys);
      if (_autoDedupTokens.length > 160) {
        _autoDedupTokens =
            _autoDedupTokens.sublist(_autoDedupTokens.length - 160);
      }

      final expense = Expense(
        id: 'auto-${DateTime.now().microsecondsSinceEpoch}-${parsed.amountPaise}',
        space: SpaceType.personal,
        title: title,
        category: category,
        amountPaise: parsed.amountPaise,
        payerName: 'You',
        createdAtUtc: parsed.createdAtUtc,
        source: ExpenseSource.auto,
      );
      addExpense(expense);
      return expense;
    } finally {
      _inflightAutoTokens.removeAll(keys);
    }
  }

  Future<List<Expense>> ingestAutoCaptureBatch(
    List<AutoCaptureRawEvent> events, {
    GeminiPostFn? geminiHttpPost,
  }) async {
    final added = <Expense>[];
    for (final ev in events) {
      final exp = await ingestAutoCaptureEvent(
        ev,
        geminiHttpPost: geminiHttpPost,
      );
      if (exp != null) added.add(exp);
    }
    return added;
  }

  // ---- Important Notifications & Budget Alerts ----

  Future<void> setNotificationConfig({
    bool? updatesEnabled,
    bool? budgetsEnabled,
    bool? autoLogEnabled,
    bool? dailyRecapEnabled,
  }) async {
    if (updatesEnabled != null) _notifUpdatesEnabled = updatesEnabled;
    if (budgetsEnabled != null) _notifBudgetsEnabled = budgetsEnabled;
    if (autoLogEnabled != null) _notifAutoLogEnabled = autoLogEnabled;
    if (dailyRecapEnabled != null) _notifDailyRecapEnabled = dailyRecapEnabled;
    await NotificationService.setConfig(
      updatesEnabled: _notifUpdatesEnabled,
      budgetsEnabled: _notifBudgetsEnabled,
      autoLogNotifEnabled: _notifAutoLogEnabled,
      dailyRecapEnabled: _notifDailyRecapEnabled,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> markNotifPermissionPrompted() async {
    if (_askedNotifPermission) return;
    _askedNotifPermission = true;
    await _persist();
  }

  Future<void> _syncDailySnapshotOnly() async {
    final currentIst = nowIst();
    final dayKey = istDayKey(currentIst);
    var todayTotalPaise = 0;
    var todayCount = 0;
    for (final e in _expenses) {
      if (e.isSettlement) continue;
      if (istDayKey(e.createdAtUtc) == dayKey) {
        todayTotalPaise += e.amountPaise;
        todayCount++;
      }
    }
    await NotificationService.updateDailySnapshot(
      dayKey: dayKey,
      totalText: formatINR(todayTotalPaise),
      count: todayCount,
    );
  }

  void _syncNotificationsAndCheckBudgets({Expense? touchedExpense}) {
    _syncDailySnapshotOnly();
    if (!_notifBudgetsEnabled || touchedExpense == null) return;
    if (touchedExpense.isSettlement) return;

    final currentIst = nowIst();
    final monthKey =
        '${currentIst.year}-${currentIst.month.toString().padLeft(2, '0')}';

    String scopeKey;
    String scopeLabel;
    int spentPaise;
    int budgetPaise;

    switch (touchedExpense.space) {
      case SpaceType.personal:
        scopeKey = 'personal:$monthKey';
        scopeLabel = 'Personal';
        spentPaise = monthTotalPaise(SpaceType.personal);
        budgetPaise = _personalBudgetPaise;
      case SpaceType.family:
        scopeKey = 'family:$monthKey';
        scopeLabel = 'Family';
        spentPaise = monthTotalPaise(SpaceType.family);
        budgetPaise = familyTotalBudgetPaise;
      case SpaceType.trip:
        final trip = tripById(touchedExpense.tripId);
        if (trip == null) return;
        scopeKey = 'trip:${trip.id}';
        scopeLabel = trip.name;
        spentPaise = monthTotalPaise(SpaceType.trip, tripId: trip.id);
        budgetPaise = trip.budgetPaise;
    }

    if (budgetPaise <= 0) return;
    final pct = (spentPaise * 100) ~/ budgetPaise;

    final key100 = '$scopeKey:100';
    final key80 = '$scopeKey:80';

    if (pct >= 100 && !_sentBudgetAlertKeys.contains(key100)) {
      _sentBudgetAlertKeys.add(key100);
      if (!_sentBudgetAlertKeys.contains(key80)) {
        _sentBudgetAlertKeys.add(key80);
      }
      _trimAlertKeys();
      _persist();
      _dispatchNotification(
        channelId: NotificationService.channelAlerts,
        id: 8000 + (scopeKey.hashCode & 0x3FF),
        title: '$scopeLabel budget exceeded ($pct%)',
        body:
            'Spent ${formatINR(spentPaise)} of ${formatINR(budgetPaise)} budget.',
      );
    } else if (pct >= 80 && pct < 100 && !_sentBudgetAlertKeys.contains(key80)) {
      _sentBudgetAlertKeys.add(key80);
      _trimAlertKeys();
      _persist();
      final left = budgetPaise - spentPaise;
      _dispatchNotification(
        channelId: NotificationService.channelAlerts,
        id: 8000 + (scopeKey.hashCode & 0x3FF),
        title: '$scopeLabel budget at $pct%',
        body:
            '${formatINR(left)} left out of ${formatINR(budgetPaise)} budget.',
      );
    }
  }

  void _trimAlertKeys() {
    if (_sentBudgetAlertKeys.length > 60) {
      _sentBudgetAlertKeys =
          _sentBudgetAlertKeys.sublist(_sentBudgetAlertKeys.length - 60);
    }
  }

  void _dispatchNotification({
    required String channelId,
    required int id,
    required String title,
    required String body,
  }) {
    final dispatcher = _notificationDispatcher;
    if (dispatcher != null) {
      dispatcher(channelId: channelId, id: id, title: title, body: body);
    } else {
      NotificationService.showLocalNotification(
        channelId: channelId,
        id: id,
        title: title,
        body: body,
      );
    }
  }
}
