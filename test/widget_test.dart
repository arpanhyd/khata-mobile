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

    test('scales splits proportionally on edit preserving exact total', () {
      final scaled = scaleSplitsProportionally(1000, {'a': 600, 'b': 300, 'c': 300});
      expect(scaled['a'], 500);
      expect(scaled['b'], 250);
      expect(scaled['c'], 250);
      expect(scaled.values.reduce((a, b) => a + b), 1000);

      final oddScaled = scaleSplitsProportionally(1000, {'a': 100, 'b': 100, 'c': 100});
      expect(oddScaled.values.reduce((a, b) => a + b), 1000);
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

    test('builds valid UPI pay URI using %20 instead of + for spaces', () {
      final uri = buildUpiUri(
        upiId: 'rahul@okaxis',
        payeeName: 'Rahul Sharma',
        amountPaise: 120050,
        note: 'Khata Goa Trip settle-up',
      );
      final raw = uri.toString();
      expect(uri.scheme, 'upi');
      expect(uri.host, 'pay');
      expect(raw, isNot(contains('+')));
      expect(raw, contains('Rahul%20Sharma'));
      expect(raw, contains('Khata%20Goa%20Trip%20settle-up'));
      expect(uri.queryParameters['pa'], 'rahul@okaxis');
      expect(uri.queryParameters['pn'], 'Rahul Sharma');
      expect(uri.queryParameters['am'], '1200.50');
      expect(uri.queryParameters['cu'], 'INR');
    });
  });

  group('SmartParser handles all prompt examples & edge cases', () {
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

    test('editing a trip expense recomputes splits and keeps balances consistent', () {
      final add = SmartParser.handle(
        'paid 3600 for Goa hotel, split with Rahul and Sneha',
        store,
      );
      expect(add.addedExpense, isNotNull);

      final edit = SmartParser.handle('change that to 300', store);
      expect(edit.updatedExpense, isNotNull);
      expect(edit.updatedExpense!.amountPaise, 30000);
      expect(edit.updatedExpense!.splits.length, 3);
      expect(
        edit.updatedExpense!.splits.values.reduce((a, b) => a + b),
        30000,
      );
      for (final share in edit.updatedExpense!.splits.values) {
        expect(share, 10000);
      }

      // Trip net balances must always sum to zero
      final balances = store.computeTripBalances(add.addedExpense!.tripId!);
      expect(balances.values.reduce((a, b) => a + b), 0);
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

    test('avoids quantity vs price misfires', () {
      final a = SmartParser.handle('2 coffees for 150', store);
      expect(a.addedExpense!.amountPaise, 15000);
      expect(a.addedExpense!.category, ExpenseCategory.food);
      expect(a.addedExpense!.title.toLowerCase(), contains('coffee'));

      final b = SmartParser.handle('2 coffees for ₹180', store);
      expect(b.addedExpense!.amountPaise, 18000);

      final c = SmartParser.handle('paid 3600 for 2 nights in Goa hotel', store);
      expect(c.addedExpense!.amountPaise, 360000);
      expect(c.addedExpense!.space, SpaceType.trip);
    });

    test('avoids payer false positives on recipient phrases', () {
      final gift = SmartParser.handle('gift for mom 500', store);
      expect(gift.addedExpense!.payerName, 'You');
      expect(gift.addedExpense!.space, SpaceType.personal);
      expect(gift.addedExpense!.category, ExpenseCategory.shopping);

      final cueBy = SmartParser.handle('groceries 450 paid by mom', store);
      expect(cueBy.addedExpense!.payerName, 'Mom');
      expect(cueBy.addedExpense!.space, SpaceType.family);

      final cueNe = SmartParser.handle('dad ne 800 diya electricity bill', store);
      expect(cueNe.addedExpense!.payerName, 'Dad');
      expect(cueNe.addedExpense!.space, SpaceType.family);
      expect(cueNe.addedExpense!.category, ExpenseCategory.bills);
    });

    test('avoids category and trip substring false positives', () {
      final team = SmartParser.handle('team outing 500', store);
      expect(team.addedExpense!.category, ExpenseCategory.fun);

      final cable = SmartParser.handle('cable bill 800', store);
      expect(cable.addedExpense!.category, ExpenseCategory.bills);

      final medium = SmartParser.handle('medium shirt 900', store);
      expect(medium.addedExpense!.category, ExpenseCategory.shopping);

      final business = SmartParser.handle('business flight 5000', store);
      expect(business.addedExpense!.category, ExpenseCategory.travel);

      final goal = SmartParser.handle('goal notebook 200', store);
      expect(goal.addedExpense!.space, SpaceType.personal);
    });
  });

  group('KhataStore sorting invariant', () {
    test('keeps expenses sorted descending by createdAtUtc', () {
      final store = KhataStore();
      final older = Expense(
        id: 'old-1',
        space: SpaceType.personal,
        title: 'Old coffee',
        category: ExpenseCategory.food,
        amountPaise: 5000,
        payerName: 'You',
        createdAtUtc: DateTime.now().toUtc().subtract(const Duration(days: 20)),
      );
      store.addExpense(older, highlight: false);

      final list = store.expensesForSpace(SpaceType.personal);
      for (var i = 0; i < list.length - 1; i++) {
        expect(
          list[i].createdAtUtc.isBefore(list[i + 1].createdAtUtc),
          isFalse,
        );
      }
    });
  });
}
