import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_pocket_expense/main.dart' show Pocket;
import 'package:quick_pocket_expense/core/ui.dart';
import 'package:quick_pocket_expense/data/model.dart';
import 'package:quick_pocket_expense/data/store.dart';
import 'package:quick_pocket_expense/data/entry_tools.dart';
import 'package:quick_pocket_expense/features/device.dart';
import 'package:quick_pocket_expense/features/expenses.dart';
import 'package:quick_pocket_expense/features/home.dart';

class BudgetStore extends Store {
  BudgetStore() : super('budget-user', '', 'Demo');
  final profiles = StreamController<Data>.broadcast();
  final expensesStream = StreamController<List<Expense>>.broadcast();
  @override
  Stream<Data> get profile => profiles.stream;
  @override
  Stream<List<Expense>> get records => expensesStream.stream;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  testWidgets('English channel keeps en-US and produces a reviewable draft', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(device, (call) async {
      expect(call.method, 'voice');
      expect(call.arguments, 'en-US');
      return 'Coffee, one hundred pounds';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    await tester.pumpWidget(
      Pocket(
        Entry(defaults, (_, _, _, _, _) async {
          fail('automatic save');
        }),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('100.00'), findsOneWidget);
    expect(find.text('Food').hitTestable(), findsOneWidget);
  });
  test('expense phrases in both languages', () {
    for (final (phrase, title, amount, cat) in [
      ('Coffee, one hundred pounds', 'Coffee', 10000, 'Food'),
      ('قهوة بمية جنيه', 'قهوة', 10000, 'Food'),
      ('مواصلات بخمسين جنيه', 'مواصلات', 5000, 'Transport'),
      ('مواصلات ب٥٠ جنيه', 'مواصلات', 5000, 'Transport'),
      ('قهوة ب100 جنيه', 'قهوة', 10000, 'Food'),
      ('قهوة ب٢٥٫٥٠ جنيه', 'قهوة', 2550, 'Food'),
      ('قهوة بخمسة وعشرين جنيه', 'قهوة', 2500, 'Food'),
      ('قهوة بمية وخمسين جنيه', 'قهوة', 15000, 'Food'),
      ('مواصلات بميتين جنيه', 'مواصلات', 20000, 'Transport'),
    ]) {
      final draft = spoken(phrase);
      expect(draft.title, title, reason: phrase);
      expect(draft.amount, amount, reason: phrase);
      expect(suggest(draft.title, defaults), cat);
    }
  });
  test('budget boundary in piastres, messages and month keys', () async {
    expect(
      [
        143999,
        144000,
        180000,
        239999,
        240000,
        240001,
      ].map((x) => warning(x, 240000)),
      [0, 1, 1, 1, 2, 3],
    );
    expect(
      budgetMessage(144000, 240000),
      'You have used 60% of your monthly budget.',
    );
    expect(budgetMessage(180000, 240000), contains('75%'));
    expect(budgetMessage(239999, 240000), isNot(contains('100%')));
    expect(budgetMessage(240000, 240000), contains('reached'));
    expect(budgetMessage(240001, 240000), contains('exceeded'));
    await prefs.setBool('ar', true);
    expect(
      budgetMessage(144000, 240000),
      'لقد استهلكت 60% من ميزانيتك الشهرية.',
    );
    expect(budgetMessage(240000, 240000), contains('بلغت'));
    expect(budgetMessage(240001, 240000), contains('تجاوزت'));
    expect(
      budgetKey(DateTime(2026, 12), 1),
      isNot(budgetKey(DateTime(2027), 1)),
    );
  });
  testWidgets(
    'Arabic provider failure, cancellation and explicit fallback never request English',
    (tester) async {
      await prefs.setBool('ar', true);
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(device, (call) async {
        calls.add(call.arguments as String);
        if (calls.length == 1) throw PlatformException(code: 'recognition');
        if (calls.length == 2) return null;
        return 'مواصلات بخمسين جنيه';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(device, null));
      await tester.pumpWidget(
        Pocket(
          Entry(defaults, (_, _, _, _, _) async {
            fail('automatic save');
          }),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'إلغاء',
        'العربية (مصر)',
        'العربية (مصر)',
        'العربية (السعودية)',
      ]) {
        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pumpAndSettle();
        expect(find.textContaining('عبر الإنترنت'), findsOneWidget);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        if (calls.length == 1) {
          expect(find.textContaining('تعذر التعرف'), findsOneWidget);
        }
        if (calls.length == 2) {
          expect(find.textContaining('تم إلغاء'), findsOneWidget);
        }
      }
      expect(calls, ['ar-EG', 'ar-EG', 'ar-SA']);
      expect(find.text('50.00'), findsOneWidget);
    },
  );
  testWidgets(
    'budget change, repeated sync, prior flags, deletion and reopen',
    (tester) async {
      final db = BudgetStore();
      final now = DateTime.now();
      final legacy = 'budget-user.system-budget-${month(now)}-1';
      await prefs.setBool(legacy, true);
      final sent = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(device, (call) async {
        if (call.method == 'allowed') return true;
        if (call.method == 'show') sent.add(call.arguments['body'] as String);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(device, null));
      Future<void> tick() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
      }

      Future<void> amount(int value) async {
        db.expensesStream.add([
          if (value > 0) Expense('id', 'Coffee', value, 'Food', now),
        ]);
        await tick();
      }

      Future<void> open() async {
        await tester.pumpWidget(Pocket(Home(db)));
        db.profiles.add({'monthlyBudget': 3000});
        await tick();
        await amount(144000);
      }

      await open();
      expect(sent, isEmpty);
      db.profiles.add({'monthlyBudget': 2400});
      await tick();
      expect(sent.single, contains('60%'));
      await amount(144000);
      await amount(0);
      await amount(150000);
      expect(sent, hasLength(1));
      await amount(240000);
      await amount(240001);
      expect(sent, hasLength(3));
      expect(sent[1], contains('reached'));
      expect(sent[2], contains('exceeded'));
      await tester.pumpWidget(const SizedBox.shrink());
      await open();
      await amount(200000);
      expect(sent, hasLength(3));
      expect(prefs.getBool(legacy), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(db.profiles.close());
      unawaited(db.expensesStream.close());
    },
  );
}
