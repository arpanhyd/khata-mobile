import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khata_mobile/core/money.dart';
import 'package:khata_mobile/core/theme.dart';
import 'package:khata_mobile/data/khata_store.dart';
import 'package:khata_mobile/models/models.dart';
import 'package:khata_mobile/screens/app_shell.dart';
import 'package:khata_mobile/services/app_updater.dart';
import 'package:khata_mobile/services/gemini_brain.dart';
import 'package:khata_mobile/services/smart_parser.dart';
import 'package:khata_mobile/widgets/khata_logo.dart';
import 'package:khata_mobile/widgets/launch_splash.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      store = KhataStore(seedSample: true);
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
      final store = KhataStore(seedSample: true);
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

  group('GeminiBrain tool calling & offline fallback', () {
    test('uses offline SmartParser when no Gemini key is set', () async {
      final store = KhataStore();
      var httpCalled = false;

      final res = await GeminiBrain.process(
        input: 'chai pe 40 kharcha',
        store: store,
        httpPost: (_, _, _) async {
          httpCalled = true;
          return const GeminiHttpResponse(statusCode: 200, body: '{}');
        },
      );

      expect(httpCalled, isFalse);
      expect(res.usedAi, isFalse);
      expect(res.addedExpense, isNotNull);
      expect(res.addedExpense!.amountPaise, 4000);
    });

    test('executes Gemini add_expense, split_expense, edit_expense, delete_expense, get_summary', () async {
      final store = KhataStore(seedSample: true);
      await store.setGeminiApiKey('test-key-123');

      Future<GeminiHttpResponse> fakeResponse(String name, Map<String, dynamic> args) async {
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'functionCall': {'name': name, 'args': args},
                    },
                  ],
                },
              },
            ],
          }),
        );
      }

      // 1. add_expense
      final addRes = await GeminiBrain.process(
        input: 'paid 1.2k for groceries for mom',
        store: store,
        httpPost: (_, headers, _) async {
          expect(headers['x-goog-api-key'], 'test-key-123');
          return fakeResponse('add_expense', {
            'amount_rupees': 1200,
            'title': 'Groceries',
            'category': 'groceries',
            'space': 'family',
            'payer_name': 'Mom',
          });
        },
      );
      expect(addRes.usedAi, isTrue);
      expect(addRes.addedExpense!.amountPaise, 120000);
      expect(addRes.addedExpense!.space, SpaceType.family);
      expect(addRes.addedExpense!.payerName, 'Mom');

      // 2. split_expense + auto-adding friend without account
      final splitRes = await GeminiBrain.process(
        input: 'paid 3000 for dinner with Rahul and Kabir',
        store: store,
        httpPost: (_, _, _) => fakeResponse('split_expense', {
          'amount_rupees': 3000,
          'title': 'Dinner',
          'category': 'food',
          'trip_name': 'Goa Trip',
          'payer_name': 'You',
          'split_mode': 'equal',
          'participants': [
            {'name': 'You'},
            {'name': 'Rahul'},
            {'name': 'Kabir'},
          ],
        }),
      );
      expect(splitRes.addedExpense!.amountPaise, 300000);
      expect(splitRes.addedExpense!.splits.length, 3);
      expect(splitRes.addedExpense!.splits.values.reduce((a, b) => a + b), 300000);

      // 3. edit_expense scales trip splits accurately
      final editRes = await GeminiBrain.process(
        input: 'actually it was 3300',
        store: store,
        httpPost: (_, _, _) => fakeResponse('edit_expense', {
          'new_amount_rupees': 3300,
        }),
      );
      expect(editRes.updatedExpense!.amountPaise, 330000);
      for (final share in editRes.updatedExpense!.splits.values) {
        expect(share, 110000);
      }

      // 4. get_summary computes exact paise from store
      final sumRes = await GeminiBrain.process(
        input: 'how much on groceries in family this month?',
        store: store,
        httpPost: (_, _, _) => fakeResponse('get_summary', {
          'category': 'groceries',
          'space': 'family',
          'period': 'month',
        }),
      );
      expect(sumRes.reply, contains('₹'));
      expect(sumRes.reply, contains('Family'));

      // 5. delete_expense
      final delRes = await GeminiBrain.process(
        input: 'undo that',
        store: store,
        httpPost: (_, _, _) => fakeResponse('delete_expense', {}),
      );
      expect(delRes.deletedExpense!.id, splitRes.addedExpense!.id);
    });

    test('rejects invalid percentage split sum from AI and asks clarification', () async {
      final store = KhataStore(seedSample: true);
      await store.setGeminiApiKey('test-key-123');

      final res = await GeminiBrain.process(
        input: 'split 1000 40% Rahul 40% Sneha',
        store: store,
        httpPost: (_, _, _) async => GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'functionCall': {
                        'name': 'split_expense',
                        'args': {
                          'amount_rupees': 1000,
                          'title': 'Snacks',
                          'category': 'food',
                          'trip_name': 'Goa Trip',
                          'split_mode': 'percent',
                          'participants': [
                            {'name': 'Rahul', 'percent': 40},
                            {'name': 'Sneha', 'percent': 40},
                          ],
                        },
                      },
                    },
                  ],
                },
              },
            ],
          }),
        ),
      );

      expect(res.addedExpense, isNull);
      expect(res.needsClarification, isTrue);
      expect(res.reply, contains('80%'));
    });

    test('falls back to offline SmartParser when Gemini request fails', () async {
      final store = KhataStore();
      await store.setGeminiApiKey('test-key-123');

      final res = await GeminiBrain.process(
        input: 'spent 250 on auto',
        store: store,
        httpPost: (_, _, _) async => throw Exception('No internet'),
      );

      expect(res.usedAi, isFalse);
      expect(res.addedExpense, isNotNull);
      expect(res.addedExpense!.amountPaise, 25000);
      expect(res.reply, contains('Offline fallback'));
    });
  });

  group('Multi-theme palettes & Trip management', () {
    test('builds light and dark themes for every KhataThemePalette', () {
      for (final p in KhataThemePalette.values) {
        final light = buildKhataTheme(Brightness.light, p);
        final dark = buildKhataTheme(Brightness.dark, p);
        expect(light.extension<KhataColors>(), isNotNull);
        expect(dark.extension<KhataColors>(), isNotNull);
        expect(light.extension<KhataColors>()!.primary, p.lightSwatch);
        expect(dark.extension<KhataColors>()!.primary, p.darkSwatch);
      }
    });

    test('updates trip name and budget and deletes trip cleanly with its expenses', () {
      final store = KhataStore(seedSample: true);
      final manali = store.createTrip(
        name: 'Manali',
        budgetPaise: 1500000,
        friendNames: ['Aarav', 'Priya'],
      );
      expect(store.trips.length, 2);

      // Update name and budget
      store.updateTrip(manali.id, name: 'Manali Snow', budgetPaise: 2200000);
      expect(store.tripById(manali.id)!.name, 'Manali Snow');
      expect(store.tripById(manali.id)!.budgetPaise, 2200000);

      // Add an expense to Manali, delete it (putting on undo stack), then delete trip
      final exp = Expense(
        id: 'manali-e1',
        space: SpaceType.trip,
        tripId: manali.id,
        title: 'Bus',
        category: ExpenseCategory.travel,
        amountPaise: 120000,
        payerName: 'You',
        payerMemberId: 'm-you',
        createdAtUtc: DateTime.now().toUtc(),
      );
      store.addExpense(exp, highlight: false);
      store.addExpense(
        exp.copyWith(id: 'manali-e2', title: 'Hotel'),
        highlight: false,
      );
      store.deleteExpense('manali-e2');
      expect(store.canUndoDelete, isTrue);

      store.setActiveTrip(manali.id);
      final removed = store.deleteTrip(manali.id);
      expect(removed, 1);
      expect(store.tripById(manali.id), isNull);
      expect(store.expensesForSpace(SpaceType.trip, tripId: manali.id), isEmpty);
      expect(store.canUndoDelete, isFalse);

      // Deleting the remaining trip switches activeSpace back to personal
      final goaId = store.trips.first.id;
      store.setActiveTrip(goaId);
      store.deleteTrip(goaId);
      expect(store.trips, isEmpty);
      expect(store.activeSpace, SpaceType.personal);
    });
  });

  group('Layout & Bottom Navigation', () {
    testWidgets('bottom nav tabs expand equally and center their labels',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = KhataStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKhataTheme(Brightness.dark),
          home: AppShell(store: store),
        ),
      );
      await tester.pump();

      final homeBox = tester.getRect(find.byIcon(Icons.home_rounded));
      final familyBox = tester.getRect(find.byIcon(Icons.group_rounded));
      final tripsBox = tester.getRect(find.byIcon(Icons.flight_takeoff_rounded));
      final settingsBox = tester.getRect(find.byIcon(Icons.settings_rounded));

      // Verify centers are evenly spaced across the 412px dock (left 14, right 14, inner pad 8)
      final gap1 = familyBox.center.dx - homeBox.center.dx;
      final gap2 = tripsBox.center.dx - familyBox.center.dx;
      final gap3 = settingsBox.center.dx - tripsBox.center.dx;

      expect((gap1 - gap2).abs(), lessThan(2.0));
      expect((gap2 - gap3).abs(), lessThan(2.0));
      expect(homeBox.center.dx, greaterThan(55.0));
      expect(settingsBox.center.dx, greaterThan(340.0));
    });
  });

  group('AppUpdater & SemVer', () {
    test('compareSemVer handles v prefixes, build metadata, and double digits', () {
      expect(compareSemVer('v1.2.0', '1.1.1'), greaterThan(0));
      expect(compareSemVer('v1.10.0', 'v1.2.9'), greaterThan(0));
      expect(compareSemVer('1.2.0+2', 'v1.2.0'), 0);
      expect(compareSemVer('1.1.1', 'v1.2.0'), lessThan(0));
    });

    test('parses latest release and APK download URL when update is available',
        () async {
      final updater = AppUpdater(
        httpGet: (_) async => (
          statusCode: 200,
          body: jsonEncode({
            'tag_name': 'v1.3.0',
            'html_url': 'https://github.com/arpanhyd/khata-mobile/releases/tag/v1.3.0',
            'body': 'Added faster splits and auto-update.',
            'assets': [
              {
                'name': 'Khata-v1.3.0.apk',
                'browser_download_url':
                    'https://github.com/arpanhyd/khata-mobile/releases/download/v1.3.0/Khata-v1.3.0.apk',
                'size': 54525952,
              },
            ],
          }),
        ),
      );

      final info = await updater.checkForUpdate(currentVersion: '1.2.0');
      expect(info, isNotNull);
      expect(info!.hasUpdate, isTrue);
      expect(info.latestVersion, '1.3.0');
      expect(
        info.apkDownloadUrl,
        'https://github.com/arpanhyd/khata-mobile/releases/download/v1.3.0/Khata-v1.3.0.apk',
      );
      expect(formatApkSize(info.apkSizeBytes!), '52.0 MB');
    });

    test('reports no update when installed version matches or exceeds release',
        () async {
      final updater = AppUpdater(
        httpGet: (_) async => (
          statusCode: 200,
          body: jsonEncode({
            'tag_name': 'v1.2.0',
            'html_url': 'https://github.com/arpanhyd/khata-mobile/releases/tag/v1.2.0',
            'assets': [],
          }),
        ),
      );

      final info = await updater.checkForUpdate(currentVersion: '1.2.0');
      expect(info, isNotNull);
      expect(info!.hasUpdate, isFalse);
      expect(info.apkDownloadUrl, isNull);
    });

    test('returns null cleanly when offline or GitHub returns error', () async {
      final errUpdater = AppUpdater(
        httpGet: (_) async => (statusCode: 404, body: '{}'),
      );
      expect(await errUpdater.checkForUpdate(), isNull);

      final offlineUpdater = AppUpdater(
        httpGet: (_) async => throw Exception('No network'),
      );
      expect(await offlineUpdater.checkForUpdate(), isNull);
    });
  });

  group('Clean launch & Fluid logo splash transition', () {
    test('KhataStore starts empty without default sample expenses or trips',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = KhataStore();
      expect(store.allExpenses, isEmpty);
      expect(store.trips, isEmpty);

      await store.init();
      expect(store.loaded, isTrue);
      expect(store.allExpenses, isEmpty);
      expect(store.trips, isEmpty);
      expect(store.activeTripId, isNull);
    });

    testWidgets(
        'KhataLaunchGate shows KhataLogo then fluidly transitions into AppShell',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = KhataStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKhataTheme(Brightness.light),
          home: KhataLaunchGate(
            store: store,
            minDisplayDuration: const Duration(milliseconds: 300),
            transitionDuration: const Duration(milliseconds: 250),
            child: AppShell(store: store),
          ),
        ),
      );

      // Splash logo & tagline are visible immediately on launch
      expect(find.byType(KhataLogo), findsOneWidget);
      expect(find.text('Your calm rupee & split ledger'), findsOneWidget);
      expect(find.text('No expenses here yet'), findsNothing);

      // Finish loading store and advance past splash hold + morph transition
      await tester.runAsync(() => store.init());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // AppShell is now visible with clean empty ledger & header logo
      expect(find.text('Your calm rupee & split ledger'), findsNothing);
      expect(find.text('No expenses here yet'), findsOneWidget);
      expect(find.byType(KhataLogo), findsOneWidget);
    });
  });
}
