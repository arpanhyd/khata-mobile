// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import '../core/money.dart';
import '../data/khata_store.dart';
import '../models/models.dart';

class SmartParseResult {
  const SmartParseResult({
    required this.reply,
    this.addedExpense,
    this.updatedExpense,
    this.deletedExpense,
    this.needsClarification = false,
  });

  final String reply;
  final Expense? addedExpense;
  final Expense? updatedExpense;
  final Expense? deletedExpense;
  final bool needsClarification;
}

/// Deterministic on-device plain-English & Hinglish expense parser.
///
/// Handles:
/// - "spent 250 on auto"
/// - "mom paid 1.2k for groceries, family"
/// - "paid 3600 for Goa hotel, split with Rahul and Sneha"
/// - "how much on food this month?"
/// - "change that to 300"
/// - "undo"
/// - "chai pe 40 kharcha"
///
/// Never guesses missing money — asks one clear question and saves a pending draft.
class SmartParser {
  static SmartParseResult handle(String input, KhataStore store) {
    final text = input.trim();
    if (text.isEmpty) {
      return const SmartParseResult(
        reply: 'Try "spent 250 on auto" or "chai pe 40 kharcha".',
      );
    }
    final lower = text.toLowerCase();

    // 1. Check if replying to a pending clarification draft
    final pending = store.pendingDraft;
    if (pending != null) {
      if (lower == 'cancel' || lower == 'nevermind' || lower == 'no') {
        store.setPendingDraft(null);
        return const SmartParseResult(reply: 'Cancelled that pending expense.');
      }
      if (pending.missingField == 'amount') {
        final paise = _extractAmountPaise(lower);
        if (paise == null || paise <= 0) {
          return const SmartParseResult(
            reply: 'Still need the amount — e.g. "250" or "1.2k".',
            needsClarification: true,
          );
        }
        store.setPendingDraft(null);
        return _commitDraft(
          store: store,
          amountPaise: paise,
          title: pending.title ?? (pending.category?.label ?? 'Expense'),
          category: pending.category ?? ExpenseCategory.food,
          space: pending.space ?? SpaceType.personal,
          tripId: pending.tripId,
          payerName: pending.payerName ?? 'You',
          splitNames: pending.splitNames,
        );
      }
    }

    // 2. Undo last expense
    if (lower == 'undo' ||
        lower == 'undo last' ||
        lower == 'delete last' ||
        lower == 'remove last') {
      final last = store.expenseById(store.lastTouchedExpenseId) ??
          store.allExpenses.firstOrNull;
      if (last == null) {
        return const SmartParseResult(reply: 'Nothing to undo yet.');
      }
      final removed = store.deleteExpense(last.id);
      if (removed == null) {
        return const SmartParseResult(reply: 'Nothing to undo yet.');
      }
      return SmartParseResult(
        reply:
            'Removed ${formatINR(removed.amountPaise)} · ${removed.title}. Total rolled back.',
        deletedExpense: removed,
      );
    }

    // 3. Edit previous expense ("change that to 300", "make it 450")
    final editMatch = RegExp(
      r'^(?:change|edit|update|make)\s+(?:that|it|last)(?:\s+to)?\s+(.+)$',
    ).firstMatch(lower);
    if (editMatch != null) {
      final newPaise = _extractAmountPaise(editMatch.group(1) ?? '');
      if (newPaise == null || newPaise <= 0) {
        return const SmartParseResult(
          reply: 'What amount should I change it to?',
          needsClarification: true,
        );
      }
      final target = store.expenseById(store.lastTouchedExpenseId) ??
          store.allExpenses.firstOrNull;
      if (target == null) {
        return const SmartParseResult(reply: 'No recent expense to edit.');
      }

      var updatedSplits = target.splits;
      if (target.space == SpaceType.trip && target.splits.isNotEmpty) {
        updatedSplits = target.splitMode == SplitMode.equal
            ? splitEqualPaise(newPaise, target.splits.keys.toList())
            : scaleSplitsProportionally(newPaise, target.splits);
      }

      final updated = target.copyWith(
        amountPaise: newPaise,
        splits: updatedSplits,
      );
      store.updateExpense(updated);
      return SmartParseResult(
        reply:
            'Updated ${updated.title} from ${formatINR(target.amountPaise)} to ${formatINR(newPaise)}.',
        updatedExpense: updated,
      );
    }

    // 4. Summary query ("how much on food this month?")
    if (lower.startsWith('how much') ||
        lower.contains('total on') ||
        (lower.contains('spent on') && lower.contains('?'))) {
      final cat = _detectCategory(lower);
      final space = RegExp(r'\bfamily\b').hasMatch(lower)
          ? SpaceType.family
          : RegExp(r'\bpersonal\b').hasMatch(lower)
              ? SpaceType.personal
              : null;
      if (cat != null) {
        final total = store.categoryMonthTotalPaise(cat, space: space);
        final scope = space == null ? 'across all spaces' : 'in ${space.label}';
        return SmartParseResult(
          reply:
              'You spent ${formatINR(total)} on ${cat.label} this month ($scope).',
        );
      }
      final targetSpace = space ?? store.activeSpace;
      final total = store.monthTotalPaise(targetSpace);
      return SmartParseResult(
        reply:
            'Total spent in ${targetSpace.label} this month is ${formatINR(total)}.',
      );
    }

    // 5. Parse a new expense entry
    final amountPaise = _extractAmountPaise(lower);
    final category = _detectCategory(lower) ?? ExpenseCategory.food;
    final payer = _detectPayer(lower, store);
    final splitNames = _extractSplitNames(text);
    final matchedTrip = _matchTrip(lower, store);
    final isFamily = RegExp(r'\b(?:family|ghar)\b').hasMatch(lower) ||
        payer == 'Mom' ||
        payer == 'Dad';

    SpaceType space;
    String? tripId;
    if (matchedTrip != null || splitNames.isNotEmpty) {
      space = SpaceType.trip;
      tripId = (matchedTrip ?? store.activeTrip)?.id;
    } else if (isFamily) {
      space = SpaceType.family;
    } else {
      space = SpaceType.personal;
    }

    final title = _extractTitle(text, category);

    // Never guess money! Ask one clear question and remember the draft.
    if (amountPaise == null || amountPaise <= 0) {
      store.setPendingDraft(
        PendingSmartDraft(
          title: title,
          category: category,
          space: space,
          tripId: tripId,
          payerName: payer,
          splitNames: splitNames,
          missingField: 'amount',
        ),
      );
      return SmartParseResult(
        reply: 'How much was "$title"?',
        needsClarification: true,
      );
    }

    return _commitDraft(
      store: store,
      amountPaise: amountPaise,
      title: title,
      category: category,
      space: space,
      tripId: tripId,
      payerName: payer,
      splitNames: splitNames,
    );
  }

  static SmartParseResult _commitDraft({
    required KhataStore store,
    required int amountPaise,
    required String title,
    required ExpenseCategory category,
    required SpaceType space,
    String? tripId,
    required String payerName,
    required List<String> splitNames,
  }) {
    String? payerMemberId;
    Map<String, int> splits = const {};

    if (space == SpaceType.trip && tripId != null) {
      final trip = store.tripById(tripId);
      if (trip != null) {
        final existingPayer = trip.members
            .where((m) => m.name.toLowerCase() == payerName.toLowerCase())
            .firstOrNull;
        final payerMember = existingPayer ??
            store.addTripFriend(tripId, name: payerName) ??
            trip.members.first;
        payerMemberId = payerMember.id;

        final participantIds = <String>{payerMember.id};
        for (final name in splitNames) {
          final friend = store.addTripFriend(tripId, name: name);
          if (friend != null) participantIds.add(friend.id);
        }
        if (participantIds.length == 1) {
          participantIds.addAll(
            (store.tripById(tripId)?.members ?? trip.members).map((m) => m.id),
          );
        }
        splits = splitEqualPaise(amountPaise, participantIds.toList());
      }
    }

    final expense = Expense(
      id: 'smart-${DateTime.now().microsecondsSinceEpoch}',
      space: space,
      tripId: tripId,
      title: title,
      category: category,
      amountPaise: amountPaise,
      payerName: payerName,
      payerMemberId: payerMemberId,
      createdAtUtc: DateTime.now().toUtc(),
      source: ExpenseSource.smart,
      splitMode: SplitMode.equal,
      splits: splits,
    );

    store.addExpense(expense);

    if (space == SpaceType.trip && splits.isNotEmpty) {
      final tripName = store.tripById(tripId)?.name ?? 'Trip';
      final each = formatINR(splits.values.first);
      return SmartParseResult(
        reply:
            'Added ${formatINR(amountPaise)} for $title in $tripName (split ${splits.length} ways · $each each).',
        addedExpense: expense,
      );
    }

    final spaceLabel = space == SpaceType.family ? 'Family' : category.label;
    final who = payerName == 'You' ? '' : ' · $payerName';
    return SmartParseResult(
      reply: 'Added ${formatINR(amountPaise)} · $title ($spaceLabel$who).',
      addedExpense: expense,
    );
  }

  /// Extracts Indian rupee amounts like "250", "1.2k", "₹3,600", "40.50".
  /// When multiple numbers appear (e.g. "2 coffees for 150"), prefers numbers
  /// with currency/unit markers (₹, rs, inr, k, thousand) or falls back to the
  /// largest/last number so quantities aren't mistaken for prices.
  static int? _extractAmountPaise(String lower) {
    final pattern = RegExp(
      r'(?:(₹|rs\.?|inr)\s*)?(\d+(?:,\d+)*(?:\.\d{1,2})?)\s*(k|thousand|rs\.?|inr)?\b',
    );

    int? bestMarked;
    int? bestUnmarked;

    for (final match in pattern.allMatches(lower)) {
      final prefix = match.group(1);
      final rawNum = (match.group(2) ?? '').replaceAll(',', '');
      final suffix = match.group(3);
      if (rawNum.isEmpty) continue;

      int paise = 0;
      if (suffix == 'k' || suffix == 'thousand') {
        final val = double.tryParse(rawNum);
        if (val == null || val <= 0) continue;
        paise = (val * 1000 * 100).round();
      } else {
        paise = parseRupeesToPaise(rawNum);
      }

      if (paise <= 0) continue;
      final isMarked = prefix != null || suffix != null;
      if (isMarked) {
        if (bestMarked == null || paise >= bestMarked) {
          bestMarked = paise;
        }
      } else {
        if (bestUnmarked == null || paise >= bestUnmarked) {
          bestUnmarked = paise;
        }
      }
    }

    return bestMarked ?? bestUnmarked;
  }

  static final Map<ExpenseCategory, List<RegExp>> _categoryPatterns = {
    ExpenseCategory.auto: [
      _word('autos?'),
      _word('rickshaws?'),
      _word('cabs?'),
      _word('uber'),
      _word('ola'),
      _word('rapido'),
      _word('metro'),
      _word('petrol'),
      _word('fuel'),
      _word('scooty'),
      _word('bus(?:es)?'),
    ],
    ExpenseCategory.groceries: [
      _prefix('grocer'),
      _prefix('vegg'),
      _word('sabzi'),
      _word('milk'),
      _word('dmart'),
      _word('blinkit'),
      _word('zepto'),
      _word('instamart'),
      _word('fruits?'),
      _word('ration'),
      _word('eggs?'),
    ],
    ExpenseCategory.food: [
      _word('food'),
      _word('chai'),
      _word('tea'),
      _word('coffees?'),
      _word('dinner'),
      _word('lunch'),
      _word('breakfast'),
      _word('snacks?'),
      _word('swiggy'),
      _word('zomato'),
      _word('biryani'),
      _word('dosas?'),
      _word('poha'),
      _word('shack'),
      _word('restaurants?'),
      _word('khana'),
    ],
    ExpenseCategory.bills: [
      _word('bills?'),
      _word('electricity'),
      _word('power'),
      _word('wifi'),
      _word('broadband'),
      _word('jio'),
      _word('airtel'),
      _word('rent'),
      _word('lpg'),
      _word('gas'),
      _word('recharge'),
      _word('bescom'),
    ],
    ExpenseCategory.shopping: [
      _prefix('shop'),
      _word('shirts?'),
      _word('shoes?'),
      _word('hoodies?'),
      _word('amazon'),
      _word('flipkart'),
      _word('myntra'),
      _word('clothes'),
      _word('dress(?:es)?'),
      _word('gifts?'),
    ],
    ExpenseCategory.health: [
      _word('meds?'),
      _word('medicines?'),
      _word('pharmacy'),
      _word('doctors?'),
      _word('hospitals?'),
      _word('clinics?'),
      _word('lab'),
      _word('checkups?'),
      _word('vitamins?'),
      _word('dawai'),
    ],
    ExpenseCategory.travel: [
      _word('hotels?'),
      _word('flights?'),
      _word('trains?'),
      _word('villas?'),
      _word('airbnb'),
      _word('stay'),
      _word('bookings?'),
      _word('trips?'),
      _word('goa'),
    ],
    ExpenseCategory.fun: [
      _word('movies?'),
      _word('cinema'),
      _word('concerts?'),
      _word('games?'),
      _word('part(?:y|ies)'),
      _word('cruise'),
      _word('tickets?'),
      _word('outing'),
    ],
  };

  static RegExp _word(String pattern) => RegExp('\\b$pattern\\b');
  static RegExp _prefix(String stem) => RegExp('\\b$stem');

  static ExpenseCategory? _detectCategory(String lower) {
    for (final entry in _categoryPatterns.entries) {
      for (final regex in entry.value) {
        if (regex.hasMatch(lower)) return entry.key;
      }
    }
    return null;
  }

  static String _detectPayer(String lower, KhataStore store) {
    const momWords = r'(?:mom|maa|mummy|ammi)';
    const dadWords = r'(?:dad|papa|abbu|appa)';

    if (_hasPayerCue(lower, momWords)) return 'Mom';
    if (_hasPayerCue(lower, dadWords)) return 'Dad';

    for (final name in store.familyMembers) {
      if (name != 'You' && _hasPayerCue(lower, RegExp.escape(name.toLowerCase()))) {
        return name;
      }
    }
    for (final trip in store.trips) {
      for (final m in trip.members) {
        if (!m.isSelf &&
            _hasPayerCue(lower, RegExp.escape(m.name.toLowerCase()))) {
          return m.name;
        }
      }
    }
    return 'You';
  }

  static bool _hasPayerCue(String lower, String namePattern) {
    final beforeVerb = RegExp(
      '\\b$namePattern\\s+(?:paid|spent|gave|ne)\\b',
    );
    final afterBy = RegExp('\\b(?:paid\\s+)?by\\s+$namePattern\\b');
    return beforeVerb.hasMatch(lower) || afterBy.hasMatch(lower);
  }

  static Trip? _matchTrip(String lower, KhataStore store) {
    for (final trip in store.trips) {
      final key = trip.name.toLowerCase().replaceAll(' trip', '').trim();
      if (key.isNotEmpty && RegExp('\\b${RegExp.escape(key)}\\b').hasMatch(lower)) {
        return trip;
      }
    }
    return null;
  }

  static List<String> _extractSplitNames(String raw) {
    final m = RegExp(r'split(?:\s+with)?\s+(.+)$', caseSensitive: false)
        .firstMatch(raw);
    if (m == null) return const [];
    final tail = (m.group(1) ?? '')
        .replaceAll(RegExp(r'[.,!?]+$'), '')
        .replaceAll(RegExp(r'\band\b', caseSensitive: false), ',');
    return tail
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.toLowerCase() != 'me' && s.toLowerCase() != 'you')
        .map((s) => s[0].toUpperCase() + s.substring(1))
        .toList();
  }

  static String _extractTitle(String raw, ExpenseCategory cat) {
    // Handle Hinglish pattern "chai pe 40 kharcha"
    final hiMatch =
        RegExp(r'^([a-zA-Z\s]+?)\s+pe\s+\d', caseSensitive: false).firstMatch(raw);
    if (hiMatch != null) {
      final phrase = hiMatch.group(1)!.trim();
      if (phrase.isNotEmpty) {
        return phrase[0].toUpperCase() + phrase.substring(1);
      }
    }

    // Handle English "for <item>" or "on <item>"
    final enMatch = RegExp(
      r'\b(?:for|on)\s+([a-zA-Z0-9\s&-]+?)(?:,|split|this month|family|$)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (enMatch != null) {
      final phrase = enMatch.group(1)!.trim();
      final isPriceOnly = RegExp(
        r'^(?:₹|rs\.?|inr)?\s*\d+(?:,\d+)*(?:\.\d{1,2})?\s*(?:k|thousand|rs\.?|inr)?$',
        caseSensitive: false,
      ).hasMatch(phrase);
      if (phrase.isNotEmpty && !isPriceOnly) {
        return phrase[0].toUpperCase() + phrase.substring(1);
      }
    }

    // Handle "<qty> <item> for <price>" (e.g. "2 coffees for 150")
    final qtyItemMatch = RegExp(
      r'^\d+\s+([a-zA-Z\s&-]+?)\s+(?:for|at|@)\s+',
      caseSensitive: false,
    ).firstMatch(raw);
    if (qtyItemMatch != null) {
      final phrase = qtyItemMatch.group(1)!.trim();
      if (phrase.isNotEmpty) {
        return phrase[0].toUpperCase() + phrase.substring(1);
      }
    }

    return cat.label;
  }
}
