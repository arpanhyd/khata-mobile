// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

/// Integer-paise Indian currency formatting, Asia/Kolkata (IST) time helpers,
/// exact split math, minimum-cash-flow settlement solver, and UPI URI builder.
///
/// All monetary values in Khata are stored and calculated strictly as integer
/// paise (1 rupee = 100 paise). Floating point is never used for money math.
library;

const Duration kIstOffset = Duration(hours: 5, minutes: 30);

const List<String> _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _fullMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Returns the given instant shifted into Asia/Kolkata wall-clock fields (stored in UTC container).
DateTime toIst(DateTime dt) => dt.toUtc().add(kIstOffset);

/// Returns current wall-clock time in Asia/Kolkata.
DateTime nowIst() => toIst(DateTime.now());

/// Format an integer number using Indian digit grouping (e.g. 125000 -> "1,25,000").
String formatIndianInteger(int value) {
  final isNeg = value < 0;
  final digits = value.abs().toString();
  if (digits.length <= 3) return isNeg ? '-$digits' : digits;

  final lastThree = digits.substring(digits.length - 3);
  final rest = digits.substring(0, digits.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < rest.length; i++) {
    buffer.write(rest[i]);
    final remaining = rest.length - i - 1;
    if (remaining > 0 && remaining % 2 == 0) {
      buffer.write(',');
    }
  }
  final result = '${buffer.toString()},$lastThree';
  return isNeg ? '-$result' : result;
}

/// Format integer paise into Indian Rupee display (e.g. 12500000 -> "₹1,25,000", 25050 -> "₹250.50").
String formatINR(int paise, {bool showZeroDecimals = false}) {
  final isNeg = paise < 0;
  final absPaise = paise.abs();
  final rupees = absPaise ~/ 100;
  final remPaise = absPaise % 100;
  final intStr = formatIndianInteger(rupees);
  final prefix = isNeg ? '-₹' : '₹';
  if (remPaise != 0 || showZeroDecimals) {
    return '$prefix$intStr.${remPaise.toString().padLeft(2, '0')}';
  }
  return '$prefix$intStr';
}

/// Format raw keypad input string (e.g. "1250.5") with Indian commas.
String formatKeypadInput(String raw) {
  if (raw.isEmpty || raw == '0') return '₹0';
  final parts = raw.split('.');
  final intPart = int.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? 0;
  final grouped = formatIndianInteger(intPart);
  if (raw.contains('.')) {
    final dec = parts.length > 1 ? parts[1] : '';
    return '₹$grouped.$dec';
  }
  return '₹$grouped';
}

/// Parse keypad string (rupees) to integer paise without floating-point drift.
int parseRupeesToPaise(String raw) {
  final cleaned = raw.trim().replaceAll(',', '').replaceAll('₹', '');
  if (cleaned.isEmpty || cleaned == '.') return 0;

  final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(cleaned);
  if (match == null) return 0;

  final rupees = int.tryParse(match.group(1) ?? '0') ?? 0;
  final decStr = match.group(2) ?? '';
  final paise = decStr.isEmpty
      ? 0
      : int.tryParse(decStr.padRight(2, '0')) ?? 0;
  return rupees * 100 + paise;
}

/// Format IST time as "09:15 AM".
String formatIstTime(DateTime utcOrLocal) {
  final ist = toIst(utcOrLocal);
  final hour24 = ist.hour;
  final suffix = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final min = ist.minute.toString().padLeft(2, '0');
  return '${hour12.toString().padLeft(2, '0')}:$min $suffix';
}

/// Day label relative to current IST date ("Today", "Yesterday", "22 Dec").
String formatIstDayLabel(DateTime utcOrLocal, {DateTime? referenceIst}) {
  final target = toIst(utcOrLocal);
  final now = referenceIst ?? nowIst();
  final targetDate = DateTime.utc(target.year, target.month, target.day);
  final todayDate = DateTime.utc(now.year, now.month, now.day);
  final diffDays = todayDate.difference(targetDate).inDays;

  if (diffDays == 0) return 'Today';
  if (diffDays == 1) return 'Yesterday';
  return '${target.day} ${_shortMonths[target.month - 1]}';
}

/// Day bucket key in YYYY-MM-DD (IST) for reliable chronological sorting.
String istDayKey(DateTime utcOrLocal) {
  final ist = toIst(utcOrLocal);
  final m = ist.month.toString().padLeft(2, '0');
  final d = ist.day.toString().padLeft(2, '0');
  return '${ist.year}-$m-$d';
}

/// Month label e.g. "December 2026".
String formatIstMonthYear(DateTime utcOrLocal) {
  final ist = toIst(utcOrLocal);
  return '${_fullMonths[ist.month - 1]} ${ist.year}';
}

/// True if two timestamps fall in the same IST calendar month.
bool isSameIstMonth(DateTime a, DateTime b) {
  final ia = toIst(a);
  final ib = toIst(b);
  return ia.year == ib.year && ia.month == ib.month;
}

/// Split integer paise equally across participants; remainder paise distributed +1 to first N.
Map<String, int> splitEqualPaise(int totalPaise, List<String> memberIds) {
  if (memberIds.isEmpty) return {};
  final base = totalPaise ~/ memberIds.length;
  final remainder = totalPaise % memberIds.length;
  final result = <String, int>{};
  for (var i = 0; i < memberIds.length; i++) {
    result[memberIds[i]] = base + (i < remainder ? 1 : 0);
  }
  return result;
}

/// Split integer paise by integer percentages (sum must equal 100); largest-remainder rounding.
Map<String, int> splitPercentPaise(
  int totalPaise,
  Map<String, int> memberPercents,
) {
  final entries = memberPercents.entries.toList();
  if (entries.isEmpty) return {};

  final result = <String, int>{};
  var allocated = 0;
  final remainders = <MapEntry<String, int>>[];

  for (final entry in entries) {
    final numerator = totalPaise * entry.value;
    final share = numerator ~/ 100;
    final rem = numerator % 100;
    result[entry.key] = share;
    allocated += share;
    remainders.add(MapEntry(entry.key, rem));
  }

  var leftover = totalPaise - allocated;
  remainders.sort((a, b) => b.value.compareTo(a.value));
  for (var i = 0; i < remainders.length && leftover > 0; i++) {
    final key = remainders[i].key;
    result[key] = (result[key] ?? 0) + 1;
    leftover--;
  }
  return result;
}

/// Scale an existing integer-paise split map proportionally to [newTotalPaise]
/// using largest-remainder rounding so the shares always sum to [newTotalPaise].
Map<String, int> scaleSplitsProportionally(
  int newTotalPaise,
  Map<String, int> oldSplits,
) {
  if (oldSplits.isEmpty) return {};
  final oldTotal = oldSplits.values.fold(0, (a, b) => a + b);
  if (oldTotal <= 0) {
    return splitEqualPaise(newTotalPaise, oldSplits.keys.toList());
  }

  final result = <String, int>{};
  var allocated = 0;
  final remainders = <MapEntry<String, int>>[];

  for (final entry in oldSplits.entries) {
    final numerator = newTotalPaise * entry.value;
    final share = numerator ~/ oldTotal;
    final rem = numerator % oldTotal;
    result[entry.key] = share;
    allocated += share;
    remainders.add(MapEntry(entry.key, rem));
  }

  var leftover = newTotalPaise - allocated;
  remainders.sort((a, b) => b.value.compareTo(a.value));
  for (var i = 0; i < remainders.length && leftover > 0; i++) {
    final key = remainders[i].key;
    result[key] = (result[key] ?? 0) + 1;
    leftover--;
  }
  return result;
}

/// A single suggested settlement payment ("from owes to amountPaise").
class SettlementTransfer {
  const SettlementTransfer({
    required this.fromMemberId,
    required this.toMemberId,
    required this.amountPaise,
  });

  final String fromMemberId;
  final String toMemberId;
  final int amountPaise;
}

/// Given net balances per member (positive = owed money, negative = owes money),
/// produce minimal settlement transfers using a greedy largest-creditor/debtor match.
List<SettlementTransfer> computeMinimalSettlements(Map<String, int> netBalances) {
  final creditors = <MapEntry<String, int>>[];
  final debtors = <MapEntry<String, int>>[];

  for (final entry in netBalances.entries) {
    if (entry.value > 0) {
      creditors.add(entry);
    } else if (entry.value < 0) {
      debtors.add(MapEntry(entry.key, -entry.value));
    }
  }

  creditors.sort((a, b) => b.value.compareTo(a.value));
  debtors.sort((a, b) => b.value.compareTo(a.value));

  final transfers = <SettlementTransfer>[];
  var ci = 0;
  var di = 0;

  while (ci < creditors.length && di < debtors.length) {
    final creditor = creditors[ci];
    final debtor = debtors[di];
    final amount = creditor.value < debtor.value ? creditor.value : debtor.value;

    if (amount > 0) {
      transfers.add(
        SettlementTransfer(
          fromMemberId: debtor.key,
          toMemberId: creditor.key,
          amountPaise: amount,
        ),
      );
    }

    final newCred = creditor.value - amount;
    final newDebt = debtor.value - amount;

    if (newCred == 0) {
      ci++;
    } else {
      creditors[ci] = MapEntry(creditor.key, newCred);
    }
    if (newDebt == 0) {
      di++;
    } else {
      debtors[di] = MapEntry(debtor.key, newDebt);
    }
  }

  return transfers;
}

/// Build a standards-compliant UPI deep link for one-tap settle-up.
/// Spaces in query parameters are encoded as %20 (never +) for Indian UPI apps.
Uri buildUpiUri({
  required String upiId,
  required String payeeName,
  required int amountPaise,
  required String note,
}) {
  final rupees = (amountPaise / 100).toStringAsFixed(2);
  final params = <String, String>{
    'pa': upiId.trim(),
    'pn': payeeName.trim(),
    'am': rupees,
    'cu': 'INR',
    'tn': note.trim(),
  };
  final query = params.entries
      .map(
        (e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
      )
      .join('&');
  return Uri.parse('upi://pay?$query');
}
