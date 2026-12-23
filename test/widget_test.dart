import 'package:flutter_test/flutter_test.dart';
import 'package:quick_pocket_expense/data/model.dart';

void main() {
  test('piastres and limits', () {
    expect(parseMoney('١٢٫٤٥'), 1245);
    expect(parseMoney('1.999'), isNull);
    expect(parseMoney('-1'), isNull);
    expect(money(123456), 'EGP 1,234.56');
    expect([0, 59, 60, 79, 80, 99, 100, 110].map((n) => warning(n, 100)), [
      0,
      0,
      1,
      1,
      1,
      1,
      2,
      3,
    ]);
    expect(warning(50, 0), 0);
  });
  test('month rollover and grouping', () {
    final d = DateTime(2026, 12, 31);
    final rows = [
      Expense('1', 'Tea', 125, 'Food', d),
      Expense('2', 'Cake', 250, 'Food', d),
      Expense('3', 'Bus', 300, 'Transport', DateTime(2027)),
    ];
    expect(rows.during(month(d), month(d, 1)).total, 375);
    expect(rows.breakdown, {'Food': 375, 'Transport': 300});
    expect(monday(DateTime(2027)), DateTime(2026, 12, 28));
    expect(Expense.read('1', rows.first.data).amount, 125);
  });
}
