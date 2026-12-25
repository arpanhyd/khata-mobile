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
      final updated = target.copyWith(amountPaise: newPaise);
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
        lower.contains('spent on') && lower.contains('?')) {
      final cat = _detectCategory(lower);
      final space = lower.contains('family')
          ? SpaceType.family
          : lower.contains('personal')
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
    final isFamily = lower.contains('family') ||
        lower.contains('ghar') ||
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
        // Ensure payer exists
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
        // If user didn't list specific names, split across all trip members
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
  static int? _extractAmountPaise(String lower) {
    final normalized = lower.replaceAll(',', '').replaceAll('₹', ' ');
    final match = RegExp(r'\b(\d+(?:\.\d{1,2})?)\s*(k|thousand|rs|inr)?\b')
        .firstMatch(normalized);
    if (match == null) return null;
    final numStr = match.group(1) ?? '';
    final suffix = match.group(2) ?? '';
    if (suffix == 'k' || suffix == 'thousand') {
      final val = double.tryParse(numStr);
      if (val == null || val <= 0) return null;
      return (val * 1000 * 100).round();
    }
    final paise = parseRupeesToPaise(numStr);
    return paise > 0 ? paise : null;
  }

  static ExpenseCategory? _detectCategory(String lower) {
    const map = <ExpenseCategory, List<String>>{
      ExpenseCategory.auto: [
        'auto',
        'rickshaw',
        'cab',
        'uber',
        'ola',
        'rapido',
        'metro',
        'petrol',
        'fuel',
        'scooty',
        'bus',
      ],
      ExpenseCategory.groceries: [
        'grocer',
        'sabzi',
        'vegg',
        'milk',
        'dmart',
        'blinkit',
        'zepto',
        'instamart',
        'fruit',
        'ration',
        'egg',
      ],
      ExpenseCategory.food: [
        'food',
        'chai',
        'tea',
        'coffee',
        'dinner',
        'lunch',
        'breakfast',
        'snack',
        'swiggy',
        'zomato',
        'biryani',
        'dosa',
        'poha',
        'shack',
        'restaurant',
        'khana',
      ],
      ExpenseCategory.bills: [
        'bill',
        'electricity',
        'power',
        'wifi',
        'broadband',
        'jio',
        'airtel',
        'rent',
        'lpg',
        'gas',
        'recharge',
        'bescom',
      ],
      ExpenseCategory.shopping: [
        'shop',
        'shirt',
        'shoe',
        'hoodie',
        'amazon',
        'flipkart',
        'myntra',
        'clothes',
        'dress',
      ],
      ExpenseCategory.health: [
        'med',
        'pharmacy',
        'doctor',
        'hospital',
        'clinic',
        'lab',
        'checkup',
        'vitamin',
        'dawai',
      ],
      ExpenseCategory.travel: [
        'hotel',
        'flight',
        'train',
        'villa',
        'airbnb',
        'stay',
        'booking',
        'trip',
        'goa',
      ],
      ExpenseCategory.fun: [
        'movie',
        'cinema',
        'concert',
        'game',
        'party',
        'cruise',
        'ticket',
        'outing',
      ],
    };

    for (final entry in map.entries) {
      for (final kw in entry.value) {
        if (lower.contains(kw)) return entry.key;
      }
    }
    return null;
  }

  static String _detectPayer(String lower, KhataStore store) {
    if (RegExp(r'\b(?:mom|maa|mummy|ammi)\b').hasMatch(lower)) return 'Mom';
    if (RegExp(r'\b(?:dad|papa|abbu|appa)\b').hasMatch(lower)) return 'Dad';
    for (final name in store.familyMembers) {
      if (name != 'You' && lower.contains('${name.toLowerCase()} paid')) {
        return name;
      }
    }
    for (final trip in store.trips) {
      for (final m in trip.members) {
        if (!m.isSelf && lower.contains('${m.name.toLowerCase()} paid')) {
          return m.name;
        }
      }
    }
    return 'You';
  }

  static Trip? _matchTrip(String lower, KhataStore store) {
    for (final trip in store.trips) {
      final key = trip.name.toLowerCase().replaceAll(' trip', '').trim();
      if (key.isNotEmpty && lower.contains(key)) return trip;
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
      if (phrase.isNotEmpty) {
        return phrase[0].toUpperCase() + phrase.substring(1);
      }
    }

    return cat.label;
  }
}
