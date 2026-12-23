import 'dart:async';

import 'package:quick_pocket_expense/features/tracking.dart';
import 'package:quick_pocket_expense/features/home.dart';
import 'package:quick_pocket_expense/data/store.dart';
import 'package:quick_pocket_expense/main.dart' show Pocket;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_pocket_expense/core/ui.dart';
import 'package:quick_pocket_expense/data/entry_tools.dart';
import 'package:quick_pocket_expense/data/model.dart';
import 'package:quick_pocket_expense/features/device.dart';
import 'package:quick_pocket_expense/features/expenses.dart';
import 'package:quick_pocket_expense/features/reports.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  test('bilingual keywords, ambiguous, custom and unknown', () {
    for (final pair in {
      'Coffee': 'Food',
      'Restaurant': 'Food',
      'Uber': 'Transport',
      'Taxi': 'Transport',
      'Netflix': 'Entertainment',
      'Cinema': 'Entertainment',
      'Electricity': 'Bills',
      'Internet': 'Bills',
      'Pharmacy': 'Health',
      'University': 'Education',
      'قهوة': 'Food',
      'مواصلات': 'Transport',
      'كهرباء': 'Bills',
      'صيدلية': 'Health',
      'Netflix taxi': 'Other',
      'Unknown': 'Other',
      'uni': 'uni',
    }.entries) {
      expect(
        suggest(pair.key, [...defaults, 'uni']),
        pair.value,
        reason: pair.key,
      );
    }
  });
  test('spoken amount and merchant', () {
    for (final s in [
      'Coffee, 100 pounds',
      'قهوة بمية جنيه',
      'قهوة ب١٠٠ جنيه',
    ]) {
      final d = spoken(s);
      expect(d.amount, 10000);
      expect(suggest(d.title, defaults), 'Food');
    }
    expect(spoken('Uber').amount, isNull);
  });
  test('strict import, date validation and duplicate key', () {
    final now = DateTime(2026, 12, 23);
    final d = transactionDraft('Uber | ٧٥٫٥٠ | 2026-12-12', now)!;
    expect(d.amount, 7550);
    expect(d.title, 'Uber');
    expect(
      importId(d.title, d.amount!, d.date!),
      importId(' uber ', 7550, DateTime(2026, 12, 12, 9)),
    );
    for (final bad in [
      'OTP | 1234 | 2026-01-01',
      'Bank message',
      'Uber | 20 | 2026-02-30',
      'Uber | 0 | 2026-02-28',
      'Uber | 2 | 2030-01-01',
    ]) {
      expect(transactionDraft(bad, now), isNull);
    }
  });
  test('old and new category labels preserve identities and amounts', () async {
    final row = Expense('one', 'Coffee', 300, 'Food', DateTime.now(), 'قهوة');
    final old = Expense.read('one', row.changes);
    await prefs.setBool('ar', true);
    expect(defaults.map(category), [
      'طعام',
      'مواصلات',
      'تسوق',
      'فواتير',
      'ترفيه',
      'صحة',
      'تعليم',
      'أخرى',
    ]);
    expect(category('uni'), 'uni');
    expect(old.title, 'Coffee');
    expect(old.notes, 'قهوة');
    expect([old, row].breakdown, {'Food': 600});
    await prefs.setBool('ar', false);
    expect(category(old.category), 'Food');
  });
  test('both system bars follow theme', () {
    for (final night in [true, false]) {
      final style = systemBars(night);
      expect(
        style.statusBarIconBrightness,
        night ? Brightness.light : Brightness.dark,
      );
      expect(
        style.systemNavigationBarIconBrightness,
        style.statusBarIconBrightness,
      );
      expect(
        style.systemNavigationBarColor,
        theme(night).scaffoldBackgroundColor,
      );
    }
  });
  testWidgets('voice denial preserves manual input, manual category wins', (
    tester,
  ) async {
    var saves = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      device,
      (call) async => throw PlatformException(code: 'denied'),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    await tester.pumpWidget(
      Pocket(
        Entry(defaults, (_, _, _, _, _) async {
          saves++;
        }),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Netflix');
    await tester.pumpAndSettle();
    expect(find.text('Entertainment').hitTestable(), findsOneWidget);
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Microphone denied'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Coffee');
    await tester.pumpAndSettle();
    expect(find.text('Transport').hitTestable(), findsOneWidget);
    expect(saves, 0);
  });
  testWidgets('Arabic speech fills an editable draft without saving', (
    tester,
  ) async {
    await prefs.setBool('ar', true);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(device, (call) async {
      expect(call.method, 'voice');
      expect(call.arguments, 'ar-EG');
      return 'قهوة بمية جنيه';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    var saves = 0;
    await tester.pumpWidget(
      Pocket(
        Entry(defaults, (_, _, _, _, _) async {
          saves++;
        }),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية (مصر)'));
    await tester.pumpAndSettle();
    expect(find.text('قهوة'), findsOneWidget);
    expect(find.text('100.00'), findsOneWidget);
    expect(find.text('طعام').hitTestable(), findsOneWidget);
    expect(saves, 0);
  });
  testWidgets('tracking requires opt-in and separate review', (tester) async {
    await tester.pumpWidget(const Pocket(Tracking('demo')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Example · Netflix'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      startsWith('Netflix | 100'),
    );
    expect(prefs.getBool('tracking.other'), isNull);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });
  testWidgets('weekly alert is scheduled once and cancelled when disabled', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(device, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    final store = AlertStore();
    await tester.pumpWidget(Pocket(Home(store)));
    store.profileEvents.add({});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    store.profileEvents.add({});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final schedule = calls.singleWhere((c) => c.method == 'schedule');
    expect(
      DateTime.fromMillisecondsSinceEpoch(schedule.arguments['when'] as int)
          .weekday,
      DateTime.monday,
    );
    store.profileEvents.add({'notifications': false});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls.last.method, 'clear');
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(store.profileEvents.close());
  });
}

class AlertStore extends Store {
  AlertStore() : super('demo', '', 'Test');
  final profileEvents = StreamController<Data>.broadcast();
  @override
  Stream<Data> get profile => profileEvents.stream;
  @override
  Stream<List<Expense>> get records => Stream.value([]);
}
