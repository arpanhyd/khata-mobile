// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/money.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import 'smart_parser.dart';

class GeminiHttpResponse {
  const GeminiHttpResponse({required this.statusCode, required this.body});
  final int statusCode;
  final String body;
}

typedef GeminiPostFn = Future<GeminiHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
  String body,
);

class BrainReply {
  const BrainReply({
    required this.reply,
    this.addedExpense,
    this.updatedExpense,
    this.deletedExpense,
    this.needsClarification = false,
    this.usedAi = false,
    this.badgeOverride,
  });

  final String reply;
  final Expense? addedExpense;
  final Expense? updatedExpense;
  final Expense? deletedExpense;
  final bool needsClarification;
  final bool usedAi;
  final String? badgeOverride;
}

/// Optional Gemini AI brain sitting in front of [KhataStore].
///
/// Flow:
/// 1. If a Gemini API key is configured, sends user text + recent chat turns +
///    user's trips, members, categories, and recent expenses to Gemini with
///    strict function-calling declarations.
/// 2. Gemini returns a structured tool call (`add_expense`, `edit_expense`,
///    `delete_expense`, `split_expense`, `get_summary`, or `ask_clarification`).
/// 3. Dart validates every argument, computes integer paise & split math, and
///    updates [KhataStore]. The AI never touches storage and never does math.
/// 4. If no key is set or the network/API fails, seamlessly falls back to the
///    deterministic on-device [SmartParser].
class GeminiBrain {
  static const String defaultModel = 'gemini-2.5-flash';

  static Uri endpointForModel(String model) => Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );

  static Future<GeminiHttpResponse> _defaultPost(
    Uri uri,
    Map<String, String> headers,
    String body,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(uri);
      headers.forEach((k, v) => request.headers.set(k, v));
      final bytes = utf8.encode(body);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(const Duration(seconds: 14));
      final responseBody = await response.transform(utf8.decoder).join();
      return GeminiHttpResponse(
        statusCode: response.statusCode,
        body: responseBody,
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<BrainReply> process({
    required String input,
    required KhataStore store,
    List<SmartChatMessage> history = const [],
    GeminiPostFn? httpPost,
  }) async {
    final text = input.trim();
    if (text.isEmpty) {
      return const BrainReply(
        reply: 'Try "spent 250 on auto" or "chai pe 40 kharcha".',
      );
    }

    if (!store.hasGeminiKey) {
      final local = SmartParser.handle(text, store);
      return BrainReply(
        reply: local.reply,
        addedExpense: local.addedExpense,
        updatedExpense: local.updatedExpense,
        deletedExpense: local.deletedExpense,
        needsClarification: local.needsClarification,
        usedAi: false,
      );
    }

    try {
      final post = httpPost ?? _defaultPost;
      final payload = buildRequestPayload(
        input: text,
        store: store,
        history: history,
      );

      final res = await post(
        endpointForModel(defaultModel),
        {
          'Content-Type': 'application/json',
          'x-goog-api-key': store.geminiApiKey,
        },
        jsonEncode(payload),
      );

      if (res.statusCode == 400 || res.statusCode == 401 || res.statusCode == 403) {
        final local = SmartParser.handle(text, store);
        return BrainReply(
          reply: '${local.reply}\n\n(Gemini key rejected — check key in Settings; used offline parser.)',
          addedExpense: local.addedExpense,
          updatedExpense: local.updatedExpense,
          deletedExpense: local.deletedExpense,
          needsClarification: local.needsClarification,
          usedAi: false,
          badgeOverride: 'Offline fallback',
        );
      }

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _offlineFallback(text, store);
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>?;
      final first = candidates?.firstOrNull as Map<String, dynamic>?;
      final content = first?['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>? ?? const [];

      Map<String, dynamic>? functionCall;
      String? textPart;
      for (final p in parts) {
        if (p is! Map<String, dynamic>) continue;
        if (p['functionCall'] is Map<String, dynamic>) {
          functionCall = p['functionCall'] as Map<String, dynamic>;
          break;
        }
        if (p['text'] is String) {
          textPart = p['text'] as String;
        }
      }

      if (functionCall != null) {
        final name = (functionCall['name'] as String?) ?? '';
        final rawArgs = functionCall['args'];
        final args = rawArgs is Map<String, dynamic>
            ? rawArgs
            : <String, dynamic>{};
        return executeToolCall(name, args, store);
      }

      if (textPart != null && textPart.trim().isNotEmpty) {
        return BrainReply(
          reply: textPart.trim(),
          usedAi: true,
          badgeOverride: 'Gemini AI',
        );
      }

      return _offlineFallback(text, store);
    } catch (_) {
      return _offlineFallback(text, store);
    }
  }

  static BrainReply _offlineFallback(String text, KhataStore store) {
    final local = SmartParser.handle(text, store);
    return BrainReply(
      reply: '${local.reply}\n\n(Offline fallback)',
      addedExpense: local.addedExpense,
      updatedExpense: local.updatedExpense,
      deletedExpense: local.deletedExpense,
      needsClarification: local.needsClarification,
      usedAi: false,
      badgeOverride: 'Offline fallback',
    );
  }

  static Map<String, dynamic> buildRequestPayload({
    required String input,
    required KhataStore store,
    required List<SmartChatMessage> history,
  }) {
    final ist = nowIst();
    final istDate =
        '${ist.year}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';

    final recentExpenses = store.allExpenses.take(8).map((e) {
      final trip = e.tripId != null ? store.tripById(e.tripId)?.name : null;
      return {
        'id': e.id,
        'title': e.title,
        'amount_inr': (e.amountPaise / 100).toStringAsFixed(
          e.amountPaise % 100 == 0 ? 0 : 2,
        ),
        'category': e.category.name,
        'space': e.space.name,
        if (trip != null) 'trip': trip,
        'payer': e.payerName,
        'day': formatIstDayLabel(e.createdAtUtc, referenceIst: ist),
      };
    }).toList();

    final tripsContext = store.trips
        .map((t) => {
              'name': t.name,
              'members': t.members.map((m) => m.name).toList(),
            })
        .toList();

    final pending = store.pendingDraft;
    final systemPrompt = '''
You are Khata's smart expense assistant for India (currency INR, timezone Asia/Kolkata, today $istDate).
Understand English, Hinglish (e.g. "chai pe 40 kharcha", "dad ne 500 diya"), and shorthand ("1.2k").
ALWAYS respond by calling exactly one tool. Never do math or answer totals from memory—use get_summary.
Never guess missing money, payer, or ambiguous trip—call ask_clarification with one short question.

Context:
- Active space: ${store.activeSpace.name}${store.activeTrip != null ? ' (active trip: ${store.activeTrip!.name})' : ''}
- Categories: ${ExpenseCategory.values.map((c) => c.name).join(', ')}
- Family members: ${store.familyMembers.join(', ')}
- Trips: ${jsonEncode(tripsContext)}
- Last touched expense ID: ${store.lastTouchedExpenseId ?? 'none'}
- Pending draft: ${pending == null ? 'none' : '{"title":"${pending.title}","missing":"${pending.missingField}","space":"${pending.space?.name}","payer":"${pending.payerName}"}'}
- Recent expenses: ${jsonEncode(recentExpenses)}

Tool rules:
- Use add_expense for personal or family expenses ("spent 250 on auto", "mom paid 1.2k for groceries, family").
- Use split_expense when splitting among trip/friends ("paid 3600 for Goa hotel, split with Rahul and Sneha").
- Use edit_expense for "change that to 300" or modifying a specific recent expense.
- Use delete_expense for "undo" or deleting a specific recent expense.
- Use get_summary for questions like "how much on food this month?".
- Use ask_clarification if amount is missing or ambiguous (e.g. "spent on chai").
''';

    final recentHistory = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    final contents = <Map<String, dynamic>>[
      for (final msg in recentHistory)
        {
          'role': msg.isUser ? 'user' : 'model',
          'parts': [
            {'text': msg.text},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': input},
        ],
      },
    ];

    return {
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'tools': [
        {
          'functionDeclarations': _functionDeclarations,
        },
      ],
      'toolConfig': {
        'functionCallingConfig': {
          'mode': 'ANY',
        },
      },
      'generationConfig': {
        'temperature': 0.1,
      },
    };
  }

  static final List<Map<String, dynamic>> _functionDeclarations = [
    {
      'name': 'add_expense',
      'description': 'Add a personal or family expense (not split among trip friends).',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'amount_rupees': {
            'type': 'NUMBER',
            'description': 'Total amount in Indian Rupees (e.g. 250 or 1200.50).',
          },
          'title': {
            'type': 'STRING',
            'description': 'Short clean description like "Auto ride" or "Groceries".',
          },
          'category': {
            'type': 'STRING',
            'enum': ExpenseCategory.values.map((c) => c.name).toList(),
          },
          'space': {
            'type': 'STRING',
            'enum': ['personal', 'family'],
          },
          'payer_name': {
            'type': 'STRING',
            'description': 'Who paid, e.g. "You", "Mom", "Dad". Defaults to "You".',
          },
        },
        'required': ['amount_rupees', 'title', 'category'],
      },
    },
    {
      'name': 'split_expense',
      'description': 'Add a trip expense split equally, by exact rupees, or by percentage among friends.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'amount_rupees': {'type': 'NUMBER'},
          'title': {'type': 'STRING'},
          'category': {
            'type': 'STRING',
            'enum': ExpenseCategory.values.map((c) => c.name).toList(),
          },
          'trip_name': {
            'type': 'STRING',
            'description': 'Trip name if mentioned, e.g. "Goa Trip".',
          },
          'payer_name': {
            'type': 'STRING',
            'description': 'Person who paid. Defaults to "You".',
          },
          'split_mode': {
            'type': 'STRING',
            'enum': ['equal', 'exact', 'percent'],
          },
          'participants': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'name': {'type': 'STRING'},
                'exact_rupees': {'type': 'NUMBER'},
                'percent': {'type': 'INTEGER'},
              },
              'required': ['name'],
            },
          },
        },
        'required': ['amount_rupees', 'title', 'category'],
      },
    },
    {
      'name': 'edit_expense',
      'description': 'Edit an existing recent expense (amount, title, or category).',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'target_expense_id': {
            'type': 'STRING',
            'description': 'Expense ID from recent expenses, or omit for the latest/last touched expense.',
          },
          'new_amount_rupees': {'type': 'NUMBER'},
          'new_title': {'type': 'STRING'},
          'new_category': {
            'type': 'STRING',
            'enum': ExpenseCategory.values.map((c) => c.name).toList(),
          },
        },
      },
    },
    {
      'name': 'delete_expense',
      'description': 'Delete or undo a recent expense.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'target_expense_id': {
            'type': 'STRING',
            'description': 'Expense ID to remove, or omit for the latest/last touched expense.',
          },
        },
      },
    },
    {
      'name': 'get_summary',
      'description': 'Answer a spending total or budget query using exact stored records.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'category': {
            'type': 'STRING',
            'enum': ExpenseCategory.values.map((c) => c.name).toList(),
          },
          'space': {
            'type': 'STRING',
            'enum': ['personal', 'family', 'trip', 'all'],
          },
          'trip_name': {'type': 'STRING'},
          'period': {
            'type': 'STRING',
            'enum': ['today', 'month'],
          },
        },
      },
    },
    {
      'name': 'ask_clarification',
      'description': 'Ask one short clarifying question when amount, person, or trip is missing or unclear.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'question': {'type': 'STRING'},
          'missing_field': {
            'type': 'STRING',
            'enum': ['amount', 'person', 'trip', 'other'],
          },
          'title': {'type': 'STRING'},
          'category': {
            'type': 'STRING',
            'enum': ExpenseCategory.values.map((c) => c.name).toList(),
          },
          'space': {
            'type': 'STRING',
            'enum': ['personal', 'family', 'trip'],
          },
          'payer_name': {'type': 'STRING'},
        },
        'required': ['question', 'missing_field'],
      },
    },
  ];

  /// Strictly validates tool arguments and executes against [KhataStore].
  static BrainReply executeToolCall(
    String name,
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    store.setPendingDraft(null);

    switch (name) {
      case 'add_expense':
        return _execAddExpense(args, store);
      case 'split_expense':
        return _execSplitExpense(args, store);
      case 'edit_expense':
        return _execEditExpense(args, store);
      case 'delete_expense':
        return _execDeleteExpense(args, store);
      case 'get_summary':
        return _execGetSummary(args, store);
      case 'ask_clarification':
        return _execAskClarification(args, store);
      default:
        return const BrainReply(
          reply: 'I did not understand that action — try rephrasing.',
          usedAi: true,
          badgeOverride: 'Gemini AI',
        );
    }
  }

  static BrainReply _execAddExpense(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final amountPaise = _parseAmountPaise(args['amount_rupees']);
    final category = ExpenseCategory.fromName(args['category'] as String?);
    final rawTitle = (args['title'] as String?)?.trim() ?? '';
    final title = rawTitle.isEmpty ? category.label : _capitalize(rawTitle);
    final payer = _normalizeName(args['payer_name'] as String?, fallback: 'You');
    final spaceArg = (args['space'] as String?)?.toLowerCase();
    final space = (spaceArg == 'family' || payer == 'Mom' || payer == 'Dad') &&
            spaceArg != 'personal'
        ? SpaceType.family
        : SpaceType.personal;

    if (amountPaise <= 0) {
      store.setPendingDraft(
        PendingSmartDraft(
          title: title,
          category: category,
          space: space,
          payerName: payer,
          missingField: 'amount',
        ),
      );
      return BrainReply(
        reply: 'How much was "$title"?',
        needsClarification: true,
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    final expense = Expense(
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      space: space,
      title: title,
      category: category,
      amountPaise: amountPaise,
      payerName: payer,
      createdAtUtc: DateTime.now().toUtc(),
      source: ExpenseSource.smart,
    );
    store.addExpense(expense);

    final spaceLabel = space == SpaceType.family ? 'Family' : category.label;
    final who = payer == 'You' ? '' : ' · $payer';
    return BrainReply(
      reply: 'Added ${formatINR(amountPaise)} · $title ($spaceLabel$who).',
      addedExpense: expense,
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static BrainReply _execSplitExpense(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final amountPaise = _parseAmountPaise(args['amount_rupees']);
    final category = ExpenseCategory.fromName(args['category'] as String?);
    final rawTitle = (args['title'] as String?)?.trim() ?? '';
    final title = rawTitle.isEmpty ? category.label : _capitalize(rawTitle);
    final payer = _normalizeName(args['payer_name'] as String?, fallback: 'You');
    final tripNameArg = (args['trip_name'] as String?)?.trim() ?? '';

    Trip? trip = _resolveTrip(tripNameArg, store);
    if (trip == null) {
      if (store.trips.length > 1) {
        final options = store.trips.map((t) => t.name).join(', ');
        return BrainReply(
          reply: 'Which trip should I add "$title" to? ($options)',
          needsClarification: true,
          usedAi: true,
          badgeOverride: 'Gemini AI',
        );
      }
      trip = store.activeTrip ??
          store.createTrip(
            name: tripNameArg.isEmpty ? 'Trip' : tripNameArg,
            budgetPaise: 2000000,
          );
    }

    if (amountPaise <= 0) {
      store.setPendingDraft(
        PendingSmartDraft(
          title: title,
          category: category,
          space: SpaceType.trip,
          tripId: trip.id,
          payerName: payer,
          missingField: 'amount',
        ),
      );
      return BrainReply(
        reply: 'How much was "$title" in ${trip.name}?',
        needsClarification: true,
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    final existingPayer = trip.members
        .where((m) => m.name.toLowerCase() == payer.toLowerCase())
        .firstOrNull;
    final payerMember = existingPayer ??
        store.addTripFriend(trip.id, name: payer) ??
        trip.members.first;

    final rawParticipants = args['participants'] as List<dynamic>? ?? const [];
    final splitMode = SplitMode.fromName(args['split_mode'] as String?);

    final participantIds = <String>{payerMember.id};
    final exactById = <String, int>{};
    final percentById = <String, int>{};

    for (final p in rawParticipants) {
      if (p is! Map<String, dynamic>) continue;
      final pName = _normalizeName(p['name'] as String?, fallback: '');
      if (pName.isEmpty) continue;
      final currentTrip = store.tripById(trip.id) ?? trip;
      final existing = currentTrip.members
          .where((m) => m.name.toLowerCase() == pName.toLowerCase())
          .firstOrNull;
      final member =
          existing ?? store.addTripFriend(trip.id, name: pName);
      if (member == null) continue;
      participantIds.add(member.id);

      final exPaise = _parseAmountPaise(p['exact_rupees']);
      if (exPaise > 0) exactById[member.id] = exPaise;

      final pct = (p['percent'] as num?)?.toInt();
      if (pct != null && pct > 0) percentById[member.id] = pct;
    }

    final updatedTrip = store.tripById(trip.id) ?? trip;
    if (participantIds.length == 1) {
      participantIds.addAll(updatedTrip.members.map((m) => m.id));
    }

    Map<String, int> splits;
    SplitMode finalMode = splitMode;

    if (splitMode == SplitMode.exact && exactById.isNotEmpty) {
      final sum = exactById.values.fold(0, (a, b) => a + b);
      if (sum != amountPaise) {
        return BrainReply(
          reply:
              'Those exact shares add up to ${formatINR(sum)}, not ${formatINR(amountPaise)}. How should I split it?',
          needsClarification: true,
          usedAi: true,
          badgeOverride: 'Gemini AI',
        );
      }
      splits = exactById;
    } else if (splitMode == SplitMode.percent && percentById.isNotEmpty) {
      final sum = percentById.values.fold(0, (a, b) => a + b);
      if (sum != 100) {
        return BrainReply(
          reply:
              'Those percentages add up to $sum%, not 100%. What percentages should I use?',
          needsClarification: true,
          usedAi: true,
          badgeOverride: 'Gemini AI',
        );
      }
      splits = splitPercentPaise(amountPaise, percentById);
    } else {
      finalMode = SplitMode.equal;
      splits = splitEqualPaise(amountPaise, participantIds.toList());
    }

    final expense = Expense(
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      space: SpaceType.trip,
      tripId: trip.id,
      title: title,
      category: category,
      amountPaise: amountPaise,
      payerName: payerMember.name,
      payerMemberId: payerMember.id,
      createdAtUtc: DateTime.now().toUtc(),
      source: ExpenseSource.smart,
      splitMode: finalMode,
      splits: splits,
    );
    store.addExpense(expense);

    final shareNote = finalMode == SplitMode.equal && splits.isNotEmpty
        ? ' · ${formatINR(splits.values.first)} each'
        : ' · ${finalMode.label} split';

    return BrainReply(
      reply:
          'Added ${formatINR(amountPaise)} for $title in ${trip.name} (split ${splits.length} ways$shareNote).',
      addedExpense: expense,
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static BrainReply _execEditExpense(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final targetId = (args['target_expense_id'] as String?)?.trim();
    final target = (targetId != null && targetId.isNotEmpty
            ? store.expenseById(targetId)
            : null) ??
        store.expenseById(store.lastTouchedExpenseId) ??
        store.allExpenses.firstOrNull;

    if (target == null) {
      return const BrainReply(
        reply: 'No recent expense found to edit.',
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    final newPaiseRaw = args['new_amount_rupees'];
    final newPaise = newPaiseRaw == null
        ? target.amountPaise
        : _parseAmountPaise(newPaiseRaw);

    if (newPaise <= 0) {
      return const BrainReply(
        reply: 'What valid amount should I update it to?',
        needsClarification: true,
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    final newTitleArg = (args['new_title'] as String?)?.trim();
    final newTitle = (newTitleArg == null || newTitleArg.isEmpty)
        ? target.title
        : _capitalize(newTitleArg);

    final newCatArg = args['new_category'] as String?;
    final newCat = newCatArg == null
        ? target.category
        : ExpenseCategory.fromName(newCatArg);

    var updatedSplits = target.splits;
    if (target.space == SpaceType.trip &&
        target.splits.isNotEmpty &&
        newPaise != target.amountPaise) {
      updatedSplits = target.splitMode == SplitMode.equal
          ? splitEqualPaise(newPaise, target.splits.keys.toList())
          : scaleSplitsProportionally(newPaise, target.splits);
    }

    final updated = target.copyWith(
      amountPaise: newPaise,
      title: newTitle,
      category: newCat,
      splits: updatedSplits,
    );
    store.updateExpense(updated);

    return BrainReply(
      reply:
          'Updated ${updated.title} to ${formatINR(updated.amountPaise)} (${updated.category.label}).',
      updatedExpense: updated,
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static BrainReply _execDeleteExpense(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final targetId = (args['target_expense_id'] as String?)?.trim();
    final target = (targetId != null && targetId.isNotEmpty
            ? store.expenseById(targetId)
            : null) ??
        store.expenseById(store.lastTouchedExpenseId) ??
        store.allExpenses.firstOrNull;

    if (target == null) {
      return const BrainReply(
        reply: 'Nothing to delete yet.',
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    final removed = store.deleteExpense(target.id);
    if (removed == null) {
      return const BrainReply(
        reply: 'Nothing to delete yet.',
        usedAi: true,
        badgeOverride: 'Gemini AI',
      );
    }

    return BrainReply(
      reply:
          'Removed ${formatINR(removed.amountPaise)} · ${removed.title}. Total rolled back.',
      deletedExpense: removed,
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static BrainReply _execGetSummary(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final catArg = args['category'] as String?;
    final cat = catArg == null ? null : ExpenseCategory.fromName(catArg);
    final spaceArg = (args['space'] as String?)?.toLowerCase();
    final tripNameArg = (args['trip_name'] as String?)?.trim() ?? '';
    final period = (args['period'] as String?)?.toLowerCase() ?? 'month';

    final nowUtc = DateTime.now().toUtc();
    final todayKey = istDayKey(nowUtc);

    SpaceType? spaceFilter;
    String? tripIdFilter;
    String scopeLabel = 'across all spaces';

    if (tripNameArg.isNotEmpty) {
      final matched = _resolveTrip(tripNameArg, store);
      if (matched != null) {
        spaceFilter = SpaceType.trip;
        tripIdFilter = matched.id;
        scopeLabel = 'in ${matched.name}';
      }
    } else if (spaceArg == 'personal') {
      spaceFilter = SpaceType.personal;
      scopeLabel = 'in Personal';
    } else if (spaceArg == 'family') {
      spaceFilter = SpaceType.family;
      scopeLabel = 'in Family';
    } else if (spaceArg == 'trip') {
      spaceFilter = SpaceType.trip;
      tripIdFilter = store.activeTripId;
      scopeLabel = 'in ${store.activeTrip?.name ?? 'Trips'}';
    }

    final totalPaise = store.allExpenses.where((e) {
      if (e.isSettlement) return false;
      if (cat != null && e.category != cat) return false;
      if (spaceFilter != null && e.space != spaceFilter) return false;
      if (tripIdFilter != null && e.tripId != tripIdFilter) return false;
      if (period == 'today') return istDayKey(e.createdAtUtc) == todayKey;
      if (spaceFilter != SpaceType.trip) {
        return isSameIstMonth(e.createdAtUtc, nowUtc);
      }
      return true;
    }).fold(0, (sum, e) => sum + e.amountPaise);

    final periodLabel = period == 'today' ? 'today' : 'this month';
    final catPart = cat == null ? '' : ' on ${cat.label}';
    return BrainReply(
      reply:
          'You spent ${formatINR(totalPaise)}$catPart $periodLabel ($scopeLabel).',
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static BrainReply _execAskClarification(
    Map<String, dynamic> args,
    KhataStore store,
  ) {
    final question = (args['question'] as String?)?.trim();
    final missingField = (args['missing_field'] as String?) ?? 'amount';
    final title = (args['title'] as String?)?.trim();
    final catArg = args['category'] as String?;
    final spaceArg = args['space'] as String?;
    final payerArg = (args['payer_name'] as String?)?.trim();

    if (missingField == 'amount') {
      store.setPendingDraft(
        PendingSmartDraft(
          title: title,
          category: catArg == null ? null : ExpenseCategory.fromName(catArg),
          space: spaceArg == null ? null : SpaceType.fromName(spaceArg),
          payerName: payerArg,
          missingField: 'amount',
        ),
      );
    }

    return BrainReply(
      reply: (question != null && question.isNotEmpty)
          ? question
          : 'Could you share the missing detail?',
      needsClarification: true,
      usedAi: true,
      badgeOverride: 'Gemini AI',
    );
  }

  static Trip? _resolveTrip(String tripNameArg, KhataStore store) {
    if (tripNameArg.isNotEmpty) {
      final lower = tripNameArg.toLowerCase();
      for (final t in store.trips) {
        final tLower = t.name.toLowerCase();
        final tShort = tLower.replaceAll(' trip', '').trim();
        if (tLower == lower ||
            tShort == lower ||
            lower.contains(tShort) ||
            tLower.contains(lower)) {
          return t;
        }
      }
    }
    if (store.trips.length == 1) return store.trips.first;
    if (store.activeSpace == SpaceType.trip) return store.activeTrip;
    return null;
  }

  static int _parseAmountPaise(dynamic raw) {
    if (raw == null) return 0;
    if (raw is int) return raw > 0 ? raw * 100 : 0;
    if (raw is num) {
      final paise = (raw * 100).round();
      return paise > 0 ? paise : 0;
    }
    if (raw is String) return parseRupeesToPaise(raw);
    return 0;
  }

  static String _normalizeName(String? raw, {required String fallback}) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) return fallback;
    return clean[0].toUpperCase() + clean.substring(1);
  }

  static String _capitalize(String s) {
    final t = s.trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1);
  }
}
