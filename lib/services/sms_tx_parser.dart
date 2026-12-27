// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:convert';
import 'dart:io';
import '../models/models.dart';
import 'gemini_brain.dart';

class AutoCaptureRawEvent {
  const AutoCaptureRawEvent({
    required this.id,
    required this.channel,
    required this.sender,
    required this.body,
    required this.receivedAtMs,
  });

  final String id;
  final String channel; // 'sms', 'sms_inbox', 'notification'
  final String sender;
  final String body;
  final int receivedAtMs;

  factory AutoCaptureRawEvent.fromMap(Map<dynamic, dynamic> map) {
    return AutoCaptureRawEvent(
      id: (map['id'] ?? '').toString(),
      channel: (map['channel'] ?? 'sms').toString(),
      sender: (map['sender'] ?? '').toString(),
      body: (map['body'] ?? '').toString(),
      receivedAtMs: (map['receivedAtMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class ParsedAutoExpense {
  const ParsedAutoExpense({
    required this.amountPaise,
    required this.title,
    required this.category,
    required this.categoryMatchedByRule,
    required this.createdAtUtc,
    this.utr,
  });

  final int amountPaise;
  final String title;
  final ExpenseCategory category;
  final bool categoryMatchedByRule;
  final DateTime createdAtUtc;
  final String? utr;

  String get dedupToken {
    if (utr != null && utr!.isNotEmpty) {
      return 'utr:${utr!.toLowerCase()}';
    }
    final bucket = createdAtUtc.millisecondsSinceEpoch ~/ 120000;
    return 'amt:$amountPaise:$bucket';
  }
}

class SmsTxParser {
  static final RegExp _otpRegex = RegExp(
    r'\b(otp|one[\s-]?time[\s-]?password|verification\s+code|auth(?:entication)?\s+code|cvv|pin|do\s+not\s+share)\b',
    caseSensitive: false,
  );

  static final RegExp _ignoreStatusRegex = RegExp(
    r'\b(failed|declined|unsuccessful|reversed|cancelled|canceled|could\s+not\s+be\s+processed|expired|invalid|due\s+on|bill\s+generated|minimum\s+due|min\.?\s*due|has\s+requested|collect\s+request|mandate\s+(?:created|approved|pending)|autopay\s+scheduled|payment\s+reminder)\b',
    caseSensitive: false,
  );

  static final RegExp _debitCueRegex = RegExp(
    r'\b(debited|spent|paid|sent|withdrawn|deducted|purchase(?:d)?|charged|dr\.?|auto[\s-]?debited|txn\s+of|transfer\s+of)\b',
    caseSensitive: false,
  );

  static final RegExp _creditCueRegex = RegExp(
    r'\b(credited|received|deposited|refund(?:ed)?|cashback|cr\.?)\b',
    caseSensitive: false,
  );

  static final RegExp _userAccountCreditedRegex = RegExp(
    r'(?:your\s+(?:a/?c|account|card|wallet)[^.\n]{0,35}\b(?:is\s+)?credited|you\s+(?:have\s+)?received\b|\bcredited\s+(?:to|in)\s+your\s+(?:a/?c|account)\b)',
    caseSensitive: false,
  );

  // Strip trailing balance / credit-limit segments before reading amount so
  // "Avl bal: INR 45,210.00" is never mistaken for the transaction amount.
  static final RegExp _balanceClauseRegex = RegExp(
    r'(?:avl\.?|available|curr(?:ent)?|closing|total)\s*(?:bal(?:ance)?|lmt|limit)[^.\n;]*',
    caseSensitive: false,
  );

  static final RegExp _currencyAmountPrefix = RegExp(
    r'(?:rs\.?|inr|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _currencyAmountSuffix = RegExp(
    r'([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*(?:rs\.?|inr|₹)',
    caseSensitive: false,
  );

  static final RegExp _utrRegex = RegExp(
    r'(?:utr|upi(?:\s*ref)?|ref(?:\s*no\.?)?|rrn|txn(?:\s*id)?|imps(?:\s*ref)?)\s*[:#/\-\s]*([a-z0-9]{8,22})',
    caseSensitive: false,
  );

  static final RegExp _upiSlashUtrRegex = RegExp(
    r'upi/([0-9]{8,16})/',
    caseSensitive: false,
  );

  static final List<({ExpenseCategory category, List<String> keywords})>
      _merchantRules = [
    (
      category: ExpenseCategory.food,
      keywords: [
        'swiggy',
        'zomato',
        'chai',
        'tea',
        'coffee',
        'cafe',
        'starbucks',
        'dominos',
        'pizza',
        'mcdonald',
        'kfc',
        'burger',
        'biryani',
        'haldiram',
        'bikanervala',
        'barbeque',
        'restaurant',
        'bakery',
        'eats',
        'diner',
        'canteen',
        'tiffin',
        'chaayos',
        'third wave',
      ],
    ),
    (
      category: ExpenseCategory.groceries,
      keywords: [
        'blinkit',
        'zepto',
        'instamart',
        'bigbasket',
        'dmart',
        'jiomart',
        'reliance fresh',
        'smart bazaar',
        'spencer',
        'more retail',
        'milk',
        'dairy',
        'mother dairy',
        'country delight',
        'kirana',
        'supermarket',
        'grocer',
        'vegetables',
        'fruits',
      ],
    ),
    (
      category: ExpenseCategory.auto,
      keywords: [
        'uber',
        'ola',
        'rapido',
        'namma yatri',
        'blusmart',
        'porter',
        'metro',
        'dmrc',
        'bmrcl',
        'fastag',
        'toll',
        'petrol',
        'diesel',
        'fuel',
        'hpcl',
        'bpcl',
        'iocl',
        'indianoil',
        'bharat petroleum',
        'shell',
        'parking',
        'auto',
        'cab',
      ],
    ),
    (
      category: ExpenseCategory.travel,
      keywords: [
        'irctc',
        'redbus',
        'abhibus',
        'makemytrip',
        'goibibo',
        'yatra',
        'cleartrip',
        'indigo',
        'air india',
        'akasa',
        'spicejet',
        'hotel',
        'oyo',
        'airbnb',
        'zostel',
        'resort',
        'flight',
      ],
    ),
    (
      category: ExpenseCategory.bills,
      keywords: [
        'bescom',
        'msedcl',
        'tata power',
        'adani electricity',
        'bses',
        'torrent power',
        'airtel',
        'jio',
        'vodafone',
        'bsnl',
        'act fibernet',
        'hathway',
        'indane',
        'hp gas',
        'bharatgas',
        'mahanagar gas',
        'igl',
        'electricity',
        'broadband',
        'wifi',
        'recharge',
        'water bill',
        'maintenance',
      ],
    ),
    (
      category: ExpenseCategory.health,
      keywords: [
        'apollo',
        '1mg',
        'pharmeasy',
        'netmeds',
        'medplus',
        'practo',
        'wellness forever',
        'pharmacy',
        'medical',
        'hospital',
        'clinic',
        'diagnostic',
        'thyrocare',
        'dr lal',
        'dental',
      ],
    ),
    (
      category: ExpenseCategory.shopping,
      keywords: [
        'amazon',
        'flipkart',
        'myntra',
        'ajio',
        'nykaa',
        'meesho',
        'tata cliq',
        'croma',
        'reliance digital',
        'decathlon',
        'ikea',
        'zudio',
        'westside',
        'uniqlo',
        'lenskart',
      ],
    ),
    (
      category: ExpenseCategory.fun,
      keywords: [
        'bookmyshow',
        'pvr',
        'inox',
        'cinepolis',
        'spotify',
        'netflix',
        'prime video',
        'hotstar',
        'youtube',
        'apple services',
        'google play',
        'steam',
        'sonyliv',
        'zee5',
      ],
    ),
  ];

  /// Attempts to deterministically parse an Indian bank SMS or UPI notification
  /// into an expense in exact integer paise. Returns `null` for OTPs, credits,
  /// balance alerts, reminders, failed attempts, or unrecognized messages.
  static ParsedAutoExpense? parse(AutoCaptureRawEvent event) {
    final text = event.body.trim();
    if (text.length < 6) return null;

    if (_otpRegex.hasMatch(text)) return null;
    if (_ignoreStatusRegex.hasMatch(text)) return null;
    if (_userAccountCreditedRegex.hasMatch(text)) return null;

    final hasDebitCue = _debitCueRegex.hasMatch(text);
    final hasCreditCue = _creditCueRegex.hasMatch(text);

    // Require a debit cue (or explicit credit rejection when no debit cue exists)
    if (!hasDebitCue) return null;
    if (hasCreditCue &&
        !RegExp(
          r'\b(?:debited|spent|paid|sent|withdrawn|deducted)\b',
          caseSensitive: false,
        ).hasMatch(text)) {
      return null;
    }

    final amountPaise = _extractPaise(text);
    if (amountPaise == null || amountPaise <= 0) return null;
    // Sanity guard: ignore absurd 10+ digit accidental ref grabs (> ₹50,00,000)
    if (amountPaise > 500000000) return null;

    final utr = _extractUtr(text);
    final title = _extractMerchantTitle(text, event.sender);
    final catMatch = categorizeMerchant('$title $text');

    final createdAtUtc = event.receivedAtMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(
            event.receivedAtMs,
            isUtc: true,
          )
        : DateTime.now().toUtc();

    return ParsedAutoExpense(
      amountPaise: amountPaise,
      title: title,
      category: catMatch.category,
      categoryMatchedByRule: catMatch.matched,
      createdAtUtc: createdAtUtc,
      utr: utr,
    );
  }

  static int? _extractPaise(String raw) {
    final sanitized = raw.replaceAll(_balanceClauseRegex, ' ');
    final m1 = _currencyAmountPrefix.firstMatch(sanitized);
    if (m1 != null) {
      return _parseNumberTokenToPaise(m1.group(1)!);
    }
    final m2 = _currencyAmountSuffix.firstMatch(sanitized);
    if (m2 != null) {
      return _parseNumberTokenToPaise(m2.group(1)!);
    }
    return null;
  }

  static int? _parseNumberTokenToPaise(String token) {
    final clean = token.replaceAll(',', '').trim();
    if (clean.isEmpty) return null;
    final parts = clean.split('.');
    final rupees = int.tryParse(parts[0]);
    if (rupees == null) return null;
    var paisePart = 0;
    if (parts.length > 1) {
      final frac = parts[1].padRight(2, '0').substring(0, 2);
      paisePart = int.tryParse(frac) ?? 0;
    }
    return rupees * 100 + paisePart;
  }

  static String? _extractUtr(String text) {
    final slashMatch = _upiSlashUtrRegex.firstMatch(text);
    if (slashMatch != null) return slashMatch.group(1);
    final m = _utrRegex.firstMatch(text);
    if (m != null) return m.group(1);
    return null;
  }

  static String _extractMerchantTitle(String text, String sender) {
    final sanitized = text.replaceAll(_balanceClauseRegex, ' ');

    // 1. "Info: UPI/123456789/MerchantName/vpa..."
    final upiSlash = RegExp(
      r'upi/[0-9]{6,}/([a-z0-9 ._-]{2,35})',
      caseSensitive: false,
    ).firstMatch(sanitized);
    if (upiSlash != null) {
      final cleaned = _cleanMerchant(upiSlash.group(1)!);
      if (cleaned.isNotEmpty) return cleaned;
    }

    // 2. Notification format: "Merchant — Paid ₹250" or "Paid ₹250 to Merchant"
    final paidTo = RegExp(
      r'\b(?:paid|sent|transferred)\s+(?:rs\.?|inr|₹)\s*[0-9,.]+\s+(?:to|at)\s+([a-z0-9 &._@-]{2,40})',
      caseSensitive: false,
    ).firstMatch(sanitized);
    if (paidTo != null) {
      final cleaned = _cleanMerchant(paidTo.group(1)!);
      if (cleaned.isNotEmpty) return cleaned;
    }

    // 3. Bank SMS format: "To CHAI POINT On 25/12/26" / "at AMAZON PAY on ..." / "to VPA rahul@okaxis"
    final toOrAt = RegExp(
      r'\b(?:to\s+(?:vpa\s+)?|at\s+|towards\s+)([a-z0-9 &._@-]{2,42}?)(?=\s+(?:on\s+\d|via\s+|ref\b|utr\b|upi\b|avl\b|if\s+not\b|not\s+you\b|\(|\d{2}[/-]\d{2})|[.,;\n]|$)',
      caseSensitive: false,
    ).firstMatch(sanitized);
    if (toOrAt != null) {
      final cleaned = _cleanMerchant(toOrAt.group(1)!);
      if (cleaned.isNotEmpty) return cleaned;
    }

    // 4. Notification prefix "Title — Paid ..." when Title isn't generic app name
    if (text.contains(' — ')) {
      final prefix = text.split(' — ').first.trim();
      final lowerPrefix = prefix.toLowerCase();
      if (prefix.length >= 2 &&
          prefix.length <= 32 &&
          !_isGenericAppTitle(lowerPrefix)) {
        final cleaned = _cleanMerchant(prefix);
        if (cleaned.isNotEmpty) return cleaned;
      }
    }

    final cleanSender = _cleanMerchant(sender);
    if (cleanSender.isNotEmpty && !_isGenericAppTitle(cleanSender.toLowerCase())) {
      return cleanSender;
    }
    return 'UPI / Bank spend';
  }

  static bool _isGenericAppTitle(String lower) {
    return lower == 'google pay' ||
        lower == 'gpay' ||
        lower == 'phonepe' ||
        lower == 'paytm' ||
        lower == 'bhim' ||
        lower == 'messages' ||
        lower == 'sms' ||
        lower.contains('bank');
  }

  static String _cleanMerchant(String raw) {
    var s = raw.trim();
    // If VPA like rahul@okaxis, keep friendly local part unless prefixed like paytmqr
    if (s.contains('@') && !s.contains(' ')) {
      final local = s.split('@').first;
      if (local.toLowerCase().startsWith('paytmqr') ||
          RegExp(r'^[0-9]+$').hasMatch(local)) {
        return 'UPI Merchant';
      }
      s = local.replaceAll('.', ' ').replaceAll('_', ' ');
    }
    s = s
        .replaceAll(RegExp(r'\s+via\s+\w+$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9 &\.\-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.isEmpty || s.length < 2) return '';
    if (s.length > 32) s = s.substring(0, 32).trim();
    // Convert ALL CAPS bank strings like "CHAI POINT" -> "Chai Point"
    if (s == s.toUpperCase()) {
      return s
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
          .join(' ');
    }
    return s[0].toUpperCase() + s.substring(1);
  }

  static ({ExpenseCategory category, bool matched}) categorizeMerchant(
    String text,
  ) {
    final lower = text.toLowerCase();
    for (final rule in _merchantRules) {
      for (final kw in rule.keywords) {
        final escaped = RegExp.escape(kw);
        if (RegExp(r'\b' + escaped + r'\b').hasMatch(lower)) {
          return (category: rule.category, matched: true);
        }
      }
    }
    return (category: ExpenseCategory.shopping, matched: false);
  }

  /// Optional privacy-safe Gemini helper: sends ONLY the sanitized merchant/title
  /// string (never the raw SMS, account mask, balance, or UTR) when enabled.
  static Future<({ExpenseCategory category, String title})?>
      categorizeUnknownMerchantWithGemini({
    required String merchantTitle,
    required String apiKey,
    GeminiPostFn? httpPost,
  }) async {
    final clean = merchantTitle.trim();
    final key = apiKey.trim();
    if (clean.isEmpty || key.isEmpty || clean == 'UPI / Bank spend') {
      return null;
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${GeminiBrain.defaultModel}:generateContent',
    );
    final payload = {
      'systemInstruction': {
        'parts': [
          {
            'text':
                'Classify an Indian merchant/payee name into one Khata category: food, auto, groceries, bills, shopping, health, travel, fun. Reply ONLY with JSON: {"category":"...","title":"Short Clean Name"}. Never invent numbers.',
          },
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': 'Merchant name: "$clean"'},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.0,
        'responseMimeType': 'application/json',
      },
    };

    try {
      final postFn = httpPost ?? _defaultPost;
      final res = await postFn(
        uri,
        {
          'Content-Type': 'application/json',
          'x-goog-api-key': key,
        },
        jsonEncode(payload),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final root = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = root['candidates'] as List<dynamic>?;
      final parts =
          (candidates?.firstOrNull?['content']?['parts'] as List<dynamic>?);
      final rawText = parts?.firstOrNull?['text'] as String?;
      if (rawText == null || rawText.trim().isEmpty) return null;
      final parsed = jsonDecode(rawText) as Map<String, dynamic>;
      final catName = (parsed['category'] as String?)?.toLowerCase().trim();
      final validCat = ExpenseCategory.values.where((c) => c.name == catName);
      if (validCat.isEmpty) return null;
      final suggestedTitle = (parsed['title'] as String?)?.trim();
      return (
        category: validCat.first,
        title: (suggestedTitle != null && suggestedTitle.isNotEmpty)
            ? suggestedTitle
            : clean,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<GeminiHttpResponse> _defaultPost(
    Uri uri,
    Map<String, String> headers,
    String body,
  ) async {
    const timeout = Duration(seconds: 4);
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.postUrl(uri).timeout(timeout);
      headers.forEach((k, v) => req.headers.set(k, v));
      req.add(utf8.encode(body));
      final res = await req.close().timeout(timeout);
      final resBody = await res.transform(utf8.decoder).join().timeout(timeout);
      return GeminiHttpResponse(statusCode: res.statusCode, body: resBody);
    } finally {
      client.close(force: true);
    }
  }
}
