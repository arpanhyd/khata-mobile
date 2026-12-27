// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khata_mobile/core/money.dart';
import 'package:khata_mobile/core/theme.dart';
import 'package:khata_mobile/data/khata_store.dart';
import 'package:khata_mobile/main.dart';
import 'package:khata_mobile/models/models.dart';
import 'package:khata_mobile/screens/app_shell.dart';
import 'package:khata_mobile/screens/settings_screen.dart';
import 'package:khata_mobile/services/app_updater.dart';
import 'package:khata_mobile/services/gemini_brain.dart';
import 'package:khata_mobile/services/smart_parser.dart';
import 'package:khata_mobile/services/sms_tx_parser.dart';
import 'package:khata_mobile/widgets/budget_dialogs.dart';
import 'package:khata_mobile/widgets/khata_logo.dart';
import 'package:khata_mobile/widgets/launch_splash.dart';
import 'package:khata_mobile/widgets/liquid_nav_dock.dart';
import 'package:khata_mobile/widgets/spend_pace_sparkline.dart';
import 'package:shared_preferences/shared_preferences.dart';

KhataStore _makeTestStoreWithSample() {
  final store = KhataStore();
  final now = DateTime.now().toUtc();
  final goa = store.createTrip(
    name: 'Goa Trip',
    budgetPaise: 3000000,
    friendNames: const ['Rahul', 'Sneha'],
  );
  store.addExpense(
    Expense(
      id: 't-food-1',
      space: SpaceType.personal,
      title: 'Filter coffee',
      category: ExpenseCategory.food,
      amountPaise: 16500,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(hours: 2)),
    ),
    highlight: false,
  );
  store.addExpense(
    Expense(
      id: 't-food-2',
      space: SpaceType.personal,
      title: 'Dinner',
      category: ExpenseCategory.food,
      amountPaise: 48000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(hours: 5)),
    ),
    highlight: false,
  );
  store.setActiveSpace(SpaceType.personal);
  store.setActiveTrip(goa.id);
  store.setActiveSpace(SpaceType.personal);
  return store;
}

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
      store = _makeTestStoreWithSample();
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
      final store = _makeTestStoreWithSample();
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
      final store = _makeTestStoreWithSample();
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
      final store = _makeTestStoreWithSample();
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
      final store = _makeTestStoreWithSample();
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

      // Splash logo & editorial caption are visible immediately on launch
      expect(find.byType(KhataLogo), findsOneWidget);
      expect(find.text('PRIVATE LEDGER · 100% ON-DEVICE'), findsOneWidget);
      expect(find.text('No expenses here yet'), findsNothing);

      // Finish loading store and advance past splash hold + morph transition
      await tester.runAsync(() => store.init());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // AppShell is now visible with clean empty ledger & header logo
      expect(find.text('PRIVATE LEDGER · 100% ON-DEVICE'), findsNothing);
      expect(find.text('No expenses here yet'), findsOneWidget);
      expect(find.byType(KhataLogo), findsOneWidget);
    });
  });

  group('SmsTxParser & Auto-Capture offline ledger', () {
    test('parses HDFC/SBI/card debit SMS into exact paise and categories', () {
      const hdfc = AutoCaptureRawEvent(
        id: '1',
        channel: 'sms',
        sender: 'VM-HDFCBK',
        body:
            'Sent Rs.250.00 From HDFC Bank A/C *1234 To CHAI POINT On 25/12/26 Ref 635912345678',
        receivedAtMs: 1766670000000,
      );
      final p1 = SmsTxParser.parse(hdfc);
      expect(p1, isNotNull);
      expect(p1!.amountPaise, 25000);
      expect(p1.title, 'Chai Point');
      expect(p1.category, ExpenseCategory.food);
      expect(p1.categoryMatchedByRule, isTrue);
      expect(p1.utr, '635912345678');

      const sbi = AutoCaptureRawEvent(
        id: '2',
        channel: 'sms',
        sender: 'AD-SBIINB',
        body:
            'Dear Customer, Your A/C XXXXX1234 has a debit by Transfer of Rs 1,240.50 on 25/12/26. Info: UPI/435918273456/Blinkit/blinkit@icici. Avl bal: INR 45,210.00',
        receivedAtMs: 1766670060000,
      );
      final p2 = SmsTxParser.parse(sbi);
      expect(p2, isNotNull);
      expect(p2!.amountPaise, 124050);
      expect(p2.title, 'Blinkit');
      expect(p2.category, ExpenseCategory.groceries);
      expect(p2.utr, '435918273456');

      const card = AutoCaptureRawEvent(
        id: '3',
        channel: 'sms',
        sender: 'AX-AXISBK',
        body:
            'INR 899.00 spent on Axis Card XX4321 at AMAZON PAY INDIA on 25-Dec-26. Avl limit: INR 80,000.00',
        receivedAtMs: 1766670120000,
      );
      final p3 = SmsTxParser.parse(card);
      expect(p3, isNotNull);
      expect(p3!.amountPaise, 89900);
      expect(p3.category, ExpenseCategory.shopping);
    });

    test('parses GPay/PhonePe notifications cleanly', () {
      const gpay = AutoCaptureRawEvent(
        id: 'n1',
        channel: 'notification',
        sender: 'Google Pay',
        body: 'Google Pay — Paid ₹165.50 to Third Wave Coffee',
        receivedAtMs: 1766670200000,
      );
      final p = SmsTxParser.parse(gpay);
      expect(p, isNotNull);
      expect(p!.amountPaise, 16550);
      expect(p.title, 'Third Wave Coffee');
      expect(p.category, ExpenseCategory.food);
    });

    test('ignores OTPs, credits, failed transactions, requests, and balance-only SMS',
        () {
      const samples = [
        '123456 is your OTP for transaction of Rs 2,500 at Flipkart. Do not share.',
        'Your A/C X1234 is credited by Rs.5,000.00 from RAHUL on 25-12-26.',
        'You have received ₹500 from Sneha via Google Pay.',
        'Transaction of Rs 500 at Swiggy failed due to insufficient funds.',
        'Rahul has requested ₹400 on PhonePe.',
        'Your credit card bill of Rs 12,450 is due on 05 Jan.',
        'Your available balance in A/C X1234 is Rs. 24,500.00',
      ];
      for (final body in samples) {
        final ev = AutoCaptureRawEvent(
          id: 'ignore',
          channel: 'sms',
          sender: 'VM-BANK',
          body: body,
          receivedAtMs: 1766670300000,
        );
        expect(SmsTxParser.parse(ev), isNull, reason: 'Should ignore: $body');
      }
    });

    test('deduplicates GPay notification + bank SMS for the same payment and optionally categorizes unknown merchant with Gemini',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = KhataStore();
      await store.init();
      await store.setGeminiApiKey('test-key');
      await store.setAutoCaptureConfig(
        notifEnabled: true,
        smsEnabled: true,
        geminiUnknownEnabled: true,
      );

      var geminiCalled = 0;
      Future<GeminiHttpResponse> fakeGemini(
        Uri _,
        Map<String, String> _,
        String body,
      ) async {
        geminiCalled++;
        // Verify raw SMS/balance is never sent — only merchant name
        expect(body, contains('Shree Balaji Traders'));
        expect(body, isNot(contains('45,210')));
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'category': 'groceries',
                        'title': 'Shree Balaji Kirana',
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
      }

      const gpayNotif = AutoCaptureRawEvent(
        id: 'n-1',
        channel: 'notification',
        sender: 'Google Pay',
        body: 'Google Pay — Paid ₹320 to Shree Balaji Traders',
        receivedAtMs: 1766671000000,
      );
      const bankSmsSamePayment = AutoCaptureRawEvent(
        id: 's-1',
        channel: 'sms',
        sender: 'VM-HDFCBK',
        body:
            'Sent Rs.320.00 From HDFC Bank A/C *1234 To SHREE BALAJI TRADERS On 25/12/26 Ref 635999991111. Avl bal: Rs.45,210',
        receivedAtMs: 1766671020000, // 20s later
      );

      final first = await store.ingestAutoCaptureEvent(
        gpayNotif,
        geminiHttpPost: fakeGemini,
      );
      final second = await store.ingestAutoCaptureEvent(
        bankSmsSamePayment,
        geminiHttpPost: fakeGemini,
      );

      expect(first, isNotNull);
      expect(first!.source, ExpenseSource.auto);
      expect(first.amountPaise, 32000);
      expect(first.category, ExpenseCategory.groceries);
      expect(first.title, 'Shree Balaji Kirana');
      expect(second, isNull); // Deduplicated!
      expect(geminiCalled, 1);
      expect(store.allExpenses.length, 1);
    });
  });

  group('Important Notifications & Budget Alerts', () {
    test('fires 80% and 100% budget alerts once per threshold per month', () async {
      SharedPreferences.setMockInitialValues({});
      final sent = <({String title, String body})>[];
      final store = KhataStore(
        notificationDispatcher: ({
          required String channelId,
          required int id,
          required String title,
          required String body,
          String? actionUrl,
        }) async {
          sent.add((title: title, body: body));
          return true;
        },
      );
      await store.init();
      store.updatePersonalBudget(100000); // ₹1,000 budget

      final now = DateTime.now().toUtc();
      // 70% -> no notification yet
      store.addExpense(
        Expense(
          id: 'b-1',
          space: SpaceType.personal,
          title: 'Rent share',
          category: ExpenseCategory.bills,
          amountPaise: 70000,
          payerName: 'You',
          createdAtUtc: now,
        ),
      );
      expect(sent, isEmpty);

      // 85% -> fires 80% warning once
      store.addExpense(
        Expense(
          id: 'b-2',
          space: SpaceType.personal,
          title: 'Dinner',
          category: ExpenseCategory.food,
          amountPaise: 15000,
          payerName: 'You',
          createdAtUtc: now,
        ),
      );
      expect(sent.length, 1);
      expect(sent.first.title, 'Personal budget at 85%');

      // 90% -> same 80-99% bucket, must not spam
      store.addExpense(
        Expense(
          id: 'b-3',
          space: SpaceType.personal,
          title: 'Chai',
          category: ExpenseCategory.food,
          amountPaise: 5000,
          payerName: 'You',
          createdAtUtc: now,
        ),
      );
      expect(sent.length, 1);

      // 110% -> fires 100% exceeded once
      store.addExpense(
        Expense(
          id: 'b-4',
          space: SpaceType.personal,
          title: 'Shopping',
          category: ExpenseCategory.shopping,
          amountPaise: 20000,
          payerName: 'You',
          createdAtUtc: now,
        ),
      );
      expect(sent.length, 2);
      expect(sent[1].title, 'Personal budget exceeded (110%)');

      // 120% -> already notified exceeded this month, must not spam
      store.addExpense(
        Expense(
          id: 'b-5',
          space: SpaceType.personal,
          title: 'Snacks',
          category: ExpenseCategory.food,
          amountPaise: 10000,
          payerName: 'You',
          createdAtUtc: now,
        ),
      );
      expect(sent.length, 2);
    });

    test('strips legacy persisted sample entries on upgrade while keeping user expenses',
        () async {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      SharedPreferences.setMockInitialValues({
        'khata_mobile_state_v1': jsonEncode({
          'trips': [
            {
              'id': 'trip-goa',
              'name': 'Goa Trip',
              'inviteCode': 'KHATA-GOA26',
              'budgetPaise': 3000000,
              'createdAtIso': nowIso,
              'members': [
                {'id': 'm-you', 'name': 'You', 'upiId': '', 'isSelf': true},
              ],
            },
          ],
          'expenses': [
            {
              'id': 'p-1',
              'space': 'personal',
              'title': 'Auto to metro',
              'category': 'auto',
              'amountPaise': 25000,
              'payerName': 'You',
              'createdAtUtc': nowIso,
              'source': 'smart',
            },
            {
              'id': 'user-1',
              'space': 'personal',
              'title': 'Real Chai',
              'category': 'food',
              'amountPaise': 4000,
              'payerName': 'You',
              'createdAtUtc': nowIso,
              'source': 'app',
            },
          ],
        }),
      });

      final store = KhataStore();
      await store.init();
      expect(store.trips, isEmpty);
      expect(store.allExpenses.length, 1);
      expect(store.allExpenses.first.id, 'user-1');
    });
  });

  group('Direct Budget Editing (Me, Family & Trips)', () {
    test('parseBudgetInputToPaise supports commas, spaces, k, and L/lac', () {
      expect(parseBudgetInputToPaise('25000'), 2500000);
      expect(parseBudgetInputToPaise('₹ 25,000'), 2500000);
      expect(parseBudgetInputToPaise('15k'), 1500000);
      expect(parseBudgetInputToPaise('1.5L'), 15000000);
      expect(parseBudgetInputToPaise('1.2 lac'), 12000000);
      expect(parseBudgetInputToPaise('abc'), 0);
    });

    test('updateFamilyTotalBudget scales category budgets cleanly to exact total', () {
      final store = KhataStore();
      store.updateFamilyTotalBudget(4500000); // ₹45,000
      expect(store.familyTotalBudgetPaise, 4500000);
    });

    testWidgets('Home hero budget pill opens Personal & Family budget editors',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = KhataStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKhataTheme(Brightness.light),
          home: AppShell(store: store),
        ),
      );
      await tester.pump();

      // Tap "of ₹25,000 budget" on Me space
      expect(find.text('of ₹25,000 budget'), findsOneWidget);
      await tester.tap(find.text('of ₹25,000 budget'));
      await tester.pumpAndSettle();

      expect(find.text('Personal monthly budget'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '35k');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(store.personalBudgetPaise, 3500000);
      expect(find.text('of ₹35,000 budget'), findsOneWidget);

      // Switch to Family tab on Home and tap its budget pill
      await tester.tap(find.text('Family').first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('of ₹'));
      await tester.pumpAndSettle();

      expect(find.text('Family Budgets'), findsOneWidget);
    });
  });

  group('Liquid Glass Sliding Dock & Narrow Phone Layout', () {
    testWidgets(
        'AppShell fits 360px phone cleanly and LiquidNavDock scrubs tabs',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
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

      // Tap Trips tab on bottom dock -> droplet glides and switches to TripsScreen
      await tester.tap(find.byIcon(Icons.flight_takeoff_rounded));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('Trips & Splits'), findsOneWidget);

      // Horizontal drag across bottom dock back toward Home tab
      final dockIcon = find.descendant(
        of: find.byType(LiquidNavDock),
        matching: find.byIcon(Icons.flight_takeoff_rounded),
      );
      final dockRect = tester.getRect(dockIcon);
      await tester.dragFrom(
        dockRect.center,
        const Offset(-160, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Me'), findsOneWidget);
    });
  });

  group('Editorial Redesign, Obsidian Theme & Parent Simple Mode (v1.4.0)', () {
    test('Obsidian Vault dark & Warm Ivory light tokens resolve accurately', () {
      final lightTheme =
          buildKhataTheme(Brightness.light, KhataThemePalette.obsidian);
      final darkTheme =
          buildKhataTheme(Brightness.dark, KhataThemePalette.obsidian);

      final lightKc = lightTheme.extension<KhataColors>()!;
      final darkKc = darkTheme.extension<KhataColors>()!;

      expect(lightKc.canvas, const Color(0xFFF7F5F0));
      expect(lightKc.primary, const Color(0xFF1A1916));
      expect(darkKc.canvas, const Color(0xFF090A0D));
      expect(darkKc.surface, const Color(0xFF12141A));
      expect(darkKc.primary, const Color(0xFFD9C3A3));
      expect(KhataThemePalette.fromName('obsidian'), KhataThemePalette.obsidian);
      expect(lightTheme.textTheme.bodyMedium?.fontFamily, KhataType.uiFamily);
    });

    test('spend-pace, daily safe spend, cumulative series & top category math are exact', () {
      final store = KhataStore();
      store.updatePersonalBudget(3100000); // ₹31,000 for Dec (31 days -> ₹1,000/day ideal)

      final refUtc = DateTime.now().toUtc();
      final refIst = toIst(refUtc);
      final day = refIst.day;

      // Add ₹2,000 food and ₹500 auto earlier today (IST)
      store.addExpense(
        Expense(
          id: 'pace-food',
          space: SpaceType.personal,
          title: 'Monthly groceries',
          category: ExpenseCategory.groceries,
          amountPaise: 200000,
          payerName: 'You',
          createdAtUtc: refUtc,
        ),
        highlight: false,
      );
      store.addExpense(
        Expense(
          id: 'pace-auto',
          space: SpaceType.personal,
          title: 'Auto',
          category: ExpenseCategory.auto,
          amountPaise: 50000,
          payerName: 'You',
          createdAtUtc: refUtc,
        ),
        highlight: false,
      );
      // Settlement must be excluded from spend pace
      store.addExpense(
        Expense(
          id: 'pace-settle',
          space: SpaceType.personal,
          title: 'Refund',
          category: ExpenseCategory.fun,
          amountPaise: 99900,
          payerName: 'You',
          isSettlement: true,
          createdAtUtc: refUtc,
        ),
        highlight: false,
      );

      expect(store.safeToSpendPaise(SpaceType.personal), 3100000 - 250000);
      final daysLeft = store.daysLeftInMonthIst(referenceIst: refIst);
      expect(
        store.dailySafeSpendPaise(SpaceType.personal, referenceIst: refIst),
        (3100000 - 250000) ~/ daysLeft,
      );

      final series = store.cumulativeDailySpendSeries(
        SpaceType.personal,
        referenceIst: refIst,
      );
      expect(series.length, day);
      expect(series.last, 250000);

      final top = store.topCategoryForMonth(
        SpaceType.personal,
        referenceIst: refIst,
      );
      expect(top, isNotNull);
      expect(top!.category, ExpenseCategory.groceries);
      expect(top.totalPaise, 200000);
    });

    test('simpleMode persists across store reload', () async {
      SharedPreferences.setMockInitialValues({});
      final store = KhataStore();
      await store.init();
      expect(store.simpleMode, isFalse);

      store.setSimpleMode(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.simpleMode, isTrue);

      final reloaded = KhataStore();
      await reloaded.init();
      expect(reloaded.simpleMode, isTrue);
    });

    testWidgets('Settings Simple Mode hides dev/AI tiles and scales text',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = KhataStore();
      await tester.pumpWidget(
        KhataApp(
          store: store,
          enableLaunchSplash: false,
          enableUpdateCheck: false,
          enableAutoCapture: false,
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Settings via bottom dock
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('Gemini AI Brain'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Export expenses as CSV'),
        200,
        scrollable: find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(find.text('Export expenses as CSV'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Auto-update via Obtainium'),
        200,
        scrollable: find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(find.text('Auto-update via Obtainium'), findsOneWidget);

      // Verify copyright footer is visible in Settings about card
      await tester.scrollUntilVisible(
        find.text('© 2026 Khata.ai. All rights reserved.'),
        250,
        scrollable: find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(find.text('© 2026 Khata.ai. All rights reserved.'), findsOneWidget);

      // Scroll all the way back to top and toggle Parent Simple Mode on
      final settingsScroll = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Simple Mode (Parents)'),
        -350,
        scrollable: settingsScroll,
      );
      await tester.drag(settingsScroll, const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(store.simpleMode, isTrue);
      expect(find.text('Gemini AI Brain'), findsNothing);
      expect(find.text('Export expenses as CSV'), findsNothing);
      expect(find.text('Auto-update via Obtainium'), findsNothing);

      final ctx = tester.element(find.byType(SettingsScreen));
      expect(MediaQuery.of(ctx).textScaler.scale(1.0), greaterThanOrEqualTo(1.15));
    });

    testWidgets(
        'Hero Bento Home with SpendPaceSparkline & Obsidian palette fits 360px cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = _makeTestStoreWithSample();
      store.setThemePalette(KhataThemePalette.obsidian);
      store.setSimpleMode(true);

      await tester.pumpWidget(
        KhataApp(
          store: store,
          enableLaunchSplash: false,
          enableUpdateCheck: false,
          enableAutoCapture: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('100% On-Device'), findsOneWidget);
      expect(find.text('SAFE TO SPEND'), findsOneWidget);
      expect(find.text('DAILY SAFE SPEND'), findsOneWidget);
      expect(find.byType(SpendPaceSparkline), findsOneWidget);
    });
  });
}
