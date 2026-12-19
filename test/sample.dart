import 'package:quick_pocket_expense/data/model.dart';
import 'package:quick_pocket_expense/data/store.dart';

class Sample extends Store {
  Sample() : super('sample', 'demo@example.com', 'Omar Hassan');
  @override
  Stream<Data> get profile =>
      Stream.value({'monthlyBudget': 10000, 'displayName': name});
  @override
  Stream<List<Expense>> get records {
    final now = DateTime.now();
    return Stream.value([
      Expense('a', 'Lunch', 45000, 'Food', now),
      Expense('b', 'Taxi', 15000, 'Transport', now),
      Expense('c', 'Groceries', 80000, 'Shopping', now),
      Expense('d', 'Internet', 50000, 'Bills', now),
      Expense('e', 'Course', 150000, 'Education', now),
      for (var i = 1; i <= 5; i++)
        Expense(
          'm$i',
          'Travel',
          [230000, 180000, 280000, 160000, 220000][i - 1],
          'Transport',
          month(now, -i),
        ),
    ]);
  }
}
