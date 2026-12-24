import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/reports/model/report.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

void main() {
  CategoryTotal spent(String id, int amount) =>
      CategoryTotal(type: EntryType.expense, categoryId: id, amount: amount);
  CategoryTotal earned(int amount) => CategoryTotal(
    type: EntryType.income,
    categoryId: 'salary',
    amount: amount,
  );

  test('adds up months and categories', () {
    final report = Report([
      (DateTime(2026, 11), [spent('food', 100), spent('bills', 250)]),
      (DateTime(2026, 12), [spent('food', 200), earned(1000)]),
    ]);
    expect([for (final m in report.months) m.left], [-350, 800]);
    expect(report.left, 450);
    expect(
      [for (final t in report.spendingByCategory) (t.categoryId, t.amount)],
      [('food', 300), ('bills', 250)],
    );
  });

  test('averages finished months since the first record', () {
    final report = Report([
      (DateTime(2026, 8), const []),
      (DateTime(2026, 9), [spent('food', 100)]),
      (DateTime(2026, 10), const []),
      (DateTime(2026, 11), [spent('food', 201), earned(900)]),
      (DateTime(2026, 12), [spent('food', 9999)]),
    ]);
    expect(report.fullMonths, hasLength(3));
    expect(report.averageSpending, 100);
    expect(report.averageIncome, 300);
  });

  test('has no average in the first month', () {
    final report = Report([
      (DateTime(2026, 11), const []),
      (DateTime(2026, 12), [spent('food', 1)]),
    ]);
    expect(report.averageSpending, isNull);
    expect(report.isEmpty, isFalse);
  });

  test('chart steps are round and always fit', () {
    expect(chartStep(0), 1);
    expect(chartStep(300000), 100000);
    expect(chartStep(400001), 200000);
    for (final largest in [1, 7, 99, 12345, 800001, 100000000000]) {
      expect(chartStep(largest) * 4, greaterThanOrEqualTo(largest));
    }
  });
}
