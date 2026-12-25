import 'package:flutter_test/flutter_test.dart';
import 'package:khata_mobile/core/money.dart';
import 'package:khata_mobile/data/khata_store.dart';
import 'package:khata_mobile/models/models.dart';
import 'package:khata_mobile/services/smart_parser.dart';

void main() {
  group('Money & Indian formatting (integer paise)', () {
    test('formats Indian grouping cleanly', () {
      expect(formatINR(0), '₹0');
      expect(formatINR(25000), '₹250');
      expect(formatINR(25050), '₹250.50');
      expect(formatINR(12500000), '₹1,25,000');
      expect(formatINR(1000000000), '₹1,00,00,000');
      expect(formatINR(-42000), '-₹420');
    });

    test('parses keypad input strictly to integer paise', () {
      expect(parseRupeesToPaise('250'), 25000);
      expect(parseRupeesToPaise('19.99'), 1999);
      expect(parseRupeesToPaise('1,250.5'), 125050);
      expect(parseRupeesToPaise('0'), 0);
      expect(parseRupeesToPaise('.'), 0);
    });

    test('splits equal paise with exact total preserved', () {
      final shares = splitEqualPaise(10000, ['a', 'b', 'c']);
      expect(shares['a'], 3334);
      expect(shares['b'], 3333);
      expect(shares['c'], 3333);
      expect(shares.values.reduce((a, b) => a + b), 10000);
    });

    test('splits percentage paise with largest-remainder accuracy', () {
      final shares = splitPercentPaise(1000, {'a': 33, 'b': 33, 'c': 34});
      expect(shares.values.reduce((a, b) => a + b), 1000);
    });

    test('computes minimal settlement transfers', () {
      final transfers = computeMinimalSettlements({
        'you': 200000,
        'rahul': -120000,
        'sneha': -80000,
      });
      expect(transfers.length, 2);
      expect(
        transfers.fold(0, (sum, t) => sum + t.amountPaise),
        200000,
      );
    });

    test('builds valid UPI pay URI', () {
      final uri = buildUpiUri(
        upiId: 'rahul@okaxis',
        payeeName: 'Rahul',
        amountPaise: 120050,
        note: 'Goa Trip',
      );
      expect(uri.scheme, 'upi');
      expect(uri.host, 'pay');
      expect(uri.queryParameters['pa'], 'rahul@okaxis');
      expect(uri.queryParameters['am'], '1200.50');
      expect(uri.queryParameters['cu'], 'INR');
    });
  });

  group('SmartParser handles all prompt examples', () {
    late KhataStore store;

    setUp(() {
      store = KhataStore();
    });

    test('"spent 250 on auto"', () {
      final r = SmartParser.handle('spent 250 on auto', store);
      expect(r.addedExpense, isNotNull);
      expect(r.addedExpense!.amountPaise, 25000);
      expect(r.addedExpense!.category, ExpenseCategory.auto);
      expect(r.addedExpense!.space, SpaceType.personal);
    });

    test('"mom paid 1.2k for groceries, family"', () {
      final r =
          SmartParser.handle('mom paid 1.2k for groceries, family', store);
      expect(r.addedExpense, isNotNull);
      expect(r.addedExpense!.amountPaise, 120000);
      expect(r.addedExpense!.payerName, 'Mom');
      expect(r.addedExpense!.category, ExpenseCategory.groceries);
      expect(r.addedExpense!.space, SpaceType.family);
    });

    test('"paid 3600 for Goa hotel, split with Rahul and Sneha"', () {
      final r = SmartParser.handle(
        'paid 3600 for Goa hotel, split with Rahul and Sneha',
        store,
      );
      expect(r.addedExpense, isNotNull);
      expect(r.addedExpense!.amountPaise, 360000);
      expect(r.addedExpense!.space, SpaceType.trip);
      expect(r.addedExpense!.splits.length, 3);
      expect(
        r.addedExpense!.splits.values.reduce((a, b) => a + b),
        360000,
      );
    });

    test('"how much on food this month?"', () {
      final r = SmartParser.handle('how much on food this month?', store);
      expect(r.addedExpense, isNull);
      expect(r.reply, contains('₹'));
      expect(r.reply.toLowerCase(), contains('food'));
    });

    test('"change that to 300" and "undo"', () {
      final add = SmartParser.handle('spent 250 on auto', store);
      expect(add.addedExpense!.amountPaise, 25000);

      final edit = SmartParser.handle('change that to 300', store);
      expect(edit.updatedExpense, isNotNull);
      expect(edit.updatedExpense!.amountPaise, 30000);

      final undo = SmartParser.handle('undo', store);
      expect(undo.deletedExpense, isNotNull);
      expect(undo.deletedExpense!.id, add.addedExpense!.id);
    });

    test('"chai pe 40 kharcha"', () {
      final r = SmartParser.handle('chai pe 40 kharcha', store);
      expect(r.addedExpense, isNotNull);
      expect(r.addedExpense!.amountPaise, 4000);
      expect(r.addedExpense!.category, ExpenseCategory.food);
      expect(r.addedExpense!.title.toLowerCase(), contains('chai'));
    });

    test('asks clarifying question when amount is missing and remembers draft', () {
      final q = SmartParser.handle('spent on chai', store);
      expect(q.needsClarification, isTrue);
      expect(q.addedExpense, isNull);
      expect(store.pendingDraft, isNotNull);

      final ans = SmartParser.handle('60', store);
      expect(ans.addedExpense, isNotNull);
      expect(ans.addedExpense!.amountPaise, 6000);
      expect(ans.addedExpense!.category, ExpenseCategory.food);
      expect(store.pendingDraft, isNull);
    });
  });
}
