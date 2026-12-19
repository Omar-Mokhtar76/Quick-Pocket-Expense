import 'dart:async';

import 'package:quick_pocket_expense/data/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_pocket_expense/main.dart' show Pocket;
import 'package:quick_pocket_expense/core/ui.dart';
import 'package:quick_pocket_expense/features/auth.dart';
import 'package:quick_pocket_expense/features/home.dart';
import 'package:quick_pocket_expense/features/expenses.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sample.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  testWidgets('onboarding, login and registration validation', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const Pocket(Access(null)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started →'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('New here'));
    await tester.tap(find.textContaining('New here'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm password'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('action-Sign Up')));
    await tester.tap(find.byKey(const ValueKey('action-Sign Up')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
  });
  testWidgets('dashboard, history, reports, preferences and RTL', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(Pocket(Home(Sample())));
    await tester.pumpAndSettle();
    expect(find.text('EGP 3,400.00'), findsWidgets);
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byKey(const ValueKey('Budget')));
    expect(find.textContaining('6,600.00'), findsOneWidget);
    await tap(find.byType(BackButton));
    await tap(find.text('History'));
    await tester.enterText(find.byType(TextField), 'Taxi');
    await tester.pumpAndSettle();
    expect(find.text('EGP 150.00'), findsWidgets);
    await tap(find.byIcon(Icons.bar_chart));
    await tester.drag(find.byType(ListView), const Offset(0, -490));
    await tester.pumpAndSettle();
    expect(find.text('Monthly trend'), findsOneWidget);
    await tap(find.byIcon(Icons.person_outline).last);
    await tap(find.byIcon(Icons.settings_outlined).first);
    await tap(find.text('Dark mode'));
    expect(dark, isTrue);
    await tap(find.text('Arabic'));
    expect(ar, isTrue);
    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('entry rejects zero and saves piastres', (tester) async {
    int? amount;
    await tester.pumpWidget(
      Pocket(
        Entry(const ['Food'], (_, n, _, _, _) async {
          amount = n;
        }),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Lunch');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.ensureVisible(find.byType(TextButton).last);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(amount, isNull);
    await tester.enterText(find.byType(TextField).at(1), '12.55');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(amount, 1255);
  });
  testWidgets(
    'read and clear notifications, confirm deletion and receive updates',
    (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sample = MutableSample();
      await tester.pumpWidget(Pocket(Home(sample)));
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byIcon(Icons.notifications_outlined));
      await tap(find.text('Mark as read').first);
      expect(find.text('Read'), findsOneWidget);
      await tap(find.text('Clear notifications'));
      expect(find.text('No notifications'), findsOneWidget);
      await tap(find.byType(BackButton));
      await tap(find.text('History'));
      await tap(find.byIcon(Icons.delete_outline).first);
      await tap(find.text('Cancel'));
      expect(find.text('Lunch'), findsOneWidget);
      await tap(find.byIcon(Icons.delete_outline).first);
      await tap(find.text('Delete'));
      expect(find.text('Lunch'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(sample.updates.close());
    },
  );
}

class MutableSample extends Sample {
  final updates = StreamController<List<Expense>>.broadcast();
  @override
  Stream<List<Expense>> get records {
    scheduleMicrotask(
      () => updates.add([Expense('id', 'Lunch', 190, 'Food', DateTime.now())]),
    );
    return updates.stream;
  }

  @override
  Future<void> remove(String id) async {
    updates.add([]);
  }
}
