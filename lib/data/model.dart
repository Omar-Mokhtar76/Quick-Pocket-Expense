import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

typedef Data = Map<String, dynamic>;
const defaults = [
  'Food',
  'Transport',
  'Shopping',
  'Bills',
  'Entertainment',
  'Health',
  'Education',
  'Other',
];
int cents(num n) => (n * 100).round();
int? parseMoney(String s) {
  s = s.trim().replaceAll('٫', '.').replaceAll(',', '.');
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i');
  }
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(s)) return null;
  return cents(double.parse(s));
}

String money(int n) => 'EGP ${NumberFormat('#,##0.00', 'en').format(n / 100)}';
DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime month(DateTime d, [int shift = 0]) =>
    DateTime(d.year, d.month + shift);
DateTime monday(DateTime d) => DateTime(d.year, d.month, d.day - d.weekday + 1);

class Expense {
  final String id, title, category, notes;
  final int amount;
  final DateTime date;
  Expense(
    this.id,
    this.title,
    this.amount,
    this.category,
    this.date, [
    this.notes = '',
  ]);
  factory Expense.read(String id, Data data) => Expense(
    id,
    data['title'],
    cents(data['amount']),
    data['category'],
    (data['date'] as Timestamp).toDate(),
    data['notes'] ?? '',
  );
  Data get data => {...changes, 'createdAt': FieldValue.serverTimestamp()};
  Data get changes => {
    'title': title,
    'amount': amount / 100,
    'category': category,
    'date': Timestamp.fromDate(date),
    'notes': notes,

    'updatedAt': FieldValue.serverTimestamp(),
  };
}

extension Stats on Iterable<Expense> {
  List<Expense> during(DateTime start, DateTime end) =>
      where((e) => !e.date.isBefore(start) && e.date.isBefore(end)).toList();
  List<Expense> through(DateTime start, DateTime last) =>
      during(day(start), DateTime(last.year, last.month, last.day + 1));
  List<int> trend(DateTime last) {
    final months = List<int>.filled(6, 0);
    for (final entry in through(month(last, -5), last)) {
      final offset =
          (last.year - entry.date.year) * 12 + last.month - entry.date.month;
      months[5 - offset] += entry.amount;
    }
    return months;
  }

  int get total => fold(0, (n, e) => n + e.amount);
  Map<String, int> get breakdown {
    final sums = <String, int>{};
    for (final e in this) {
      sums[e.category] = (sums[e.category] ?? 0) + e.amount;
    }
    return sums;
  }
}

const earlyBudgetPercent = 60;

int warning(int spent, int limit) {
  if (limit <= 0) return 0;
  if (spent > limit) return 3;
  if (spent == limit) return 2;
  return spent * 100 >= limit * earlyBudgetPercent ? 1 : 0;
}

// Truncate fractional percentages so the display never rounds up to the next level.
String usagePercent(int spent, int limit) {
  if (limit <= 0) return '0';
  final hundredths = spent * 10000 ~/ limit;
  final whole = hundredths ~/ 100;
  final fraction = (hundredths % 100)
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? '$whole' : '$whole.$fraction';
}

String budgetKey(DateTime now, int level) {
  // Keep the old reached flag. Give the new early and exceeded stages their own monthly history.
  final stage = switch (level) {
    1 => 'early$earlyBudgetPercent',
    2 => '2',
    3 => 'exceeded',
    _ => 'normal',
  };
  return 'budget-${month(now)}-$stage';
}
