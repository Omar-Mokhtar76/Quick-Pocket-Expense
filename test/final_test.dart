import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_pocket_expense/core/ui.dart';
import 'package:quick_pocket_expense/main.dart' show Pocket;
import 'package:quick_pocket_expense/data/model.dart';
import 'package:quick_pocket_expense/data/store.dart';
import 'package:quick_pocket_expense/features/home.dart';
import 'package:quick_pocket_expense/features/expenses.dart';

import 'sample.dart';

class Ledger extends Store {
  Ledger(String uid) : super(uid, '$uid@example.com', uid);
  final updates = StreamController<List<Expense>>.broadcast();
  final items = <String, Expense>{};
  @override
  Stream<Data> get profile => Stream.value({
    'monthlyBudget': 100,
    'customCategories': ['Travel'],
  });
  @override
  Stream<List<Expense>> get records {
    scheduleMicrotask(refresh);
    return updates.stream;
  }

  void refresh() => updates.add(items.values.toList());
  @override
  String nextId() => 'item-${items.length}';
  @override
  Future<void> add(Expense e) async {
    items[e.id] = e;
    refresh();
  }

  @override
  Future<void> revise(Expense e) async {
    if (!items.containsKey(e.id)) throw StateError('Missing record');
    items[e.id] = e;
    refresh();
  }
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 860);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  test('trend stops at the selected final day across a year boundary', () {
    final rows = [
      Expense('1', 'A', 100, 'Bills', DateTime(2025, 12, 31)),
      Expense('2', 'B', 320, 'Food', DateTime(2026, 1, 8, 23, 59)),
      Expense('3', 'C', 999, 'Food', DateTime(2026, 1, 9)),
    ];
    expect(rows.trend(DateTime(2026, 1, 8)), [0, 0, 0, 0, 100, 320]);
    expect(rows.through(DateTime(2026, 1, 8), DateTime(2026, 1, 8)).total, 320);
    expect(rows.last.changes.containsKey('createdAt'), false);
    expect(rows.last.changes['amount'], 9.99);
  });
  testWidgets('create and edit one record, stream new total and warning', (
    tester,
  ) async {
    phone(tester);
    final db = Ledger('Test');
    await tester.pumpWidget(Pocket(Home(db)));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('Add Expense')));
    await tester.enterText(find.byType(TextField).first, 'Tea');
    await tester.enterText(find.byType(TextField).at(1), '80.50');
    await tap(tester, find.byKey(const ValueKey('action-Add Expense')));
    expect(db.items.values.single.amount, 8050);
    expect(find.textContaining('You have used 80.5%'), findsOneWidget);
    await tap(tester, find.text('History'));
    await tap(tester, find.byIcon(Icons.edit_outlined).first);
    expect(find.text('Tea'), findsOneWidget);
    expect(find.text('80.50'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Coffee');
    await tester.enterText(find.byType(TextField).at(1), '102.75');
    await tester.enterText(find.byType(TextField).last, 'Team');
    await tap(tester, find.byKey(const ValueKey('action-Save changes')));
    expect(db.items.keys.single, 'item-0');
    expect(db.items.values.single.notes, 'Team');
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('EGP 102.75'), findsWidgets);
    await tap(tester, find.byIcon(Icons.home_rounded));
    expect(find.textContaining('EGP -2.75'), findsOneWidget);
    expect(
      find.textContaining('You have exceeded your monthly budget'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(db.updates.close());
  });
  testWidgets('category and search intersect, All resets the category', (
    tester,
  ) async {
    phone(tester);
    final rows = await Sample().records.first;
    await tester.pumpWidget(
      Pocket(Scaffold(body: History(rows, defaults, (_) {}, (_) {}))),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(ChoiceChip, 'Food'));
    expect(find.text('EGP 450.00'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Taxi');
    await tester.pumpAndSettle();
    expect(find.text('No expenses found'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'All'));
    expect(find.widgetWithText(ListTile, 'Taxi'), findsOneWidget);
    expect(find.text('EGP 150.00'), findsWidgets);
  });
  testWidgets('account change disposes an open editor and scoped alerts', (
    tester,
  ) async {
    phone(tester);
    final first = Ledger('First'), second = Ledger('Second');
    await prefs.setInt('First.week-${monday(DateTime.now())}', 2);
    Widget session(Ledger db) => Pocket(Home(db), key: ValueKey(db.uid));
    await tester.pumpWidget(session(first));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('Add Expense')));
    await tester.enterText(find.byType(TextField).first, 'Private entry');
    await tester.pumpWidget(session(second));
    await tester.pumpAndSettle();
    expect(find.byType(Entry), findsNothing);
    expect(find.textContaining('Second'), findsOneWidget);
    await tap(tester, find.byIcon(Icons.notifications_outlined));
    expect(find.text('Mark as read'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(first.updates.close());
    unawaited(second.updates.close());
  });
  testWidgets('narrow dark Arabic dashboard and reports', (tester) async {
    phone(tester);
    tester.view.physicalSize = const Size(320, 720);
    await prefs.setBool('ar', true);
    await prefs.setBool('dark', true);
    await tester.pumpWidget(Pocket(Home(Sample())));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
    await tap(tester, find.byKey(const ValueKey('التقارير')));
    await tap(tester, find.text('سنوي'));
    expect(find.text('المصروفات حسب الفئة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
