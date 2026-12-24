import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

void main() {
  Budget budget(String? category, {int limit = 10000, int threshold = 80}) =>
      Budget(
        id: category ?? 'all',
        categoryId: category,
        limit: limit,
        alertThreshold: threshold,
      );

  test('status changes exactly at the warning level and past the limit', () {
    BudgetStatus status(int spent) =>
        BudgetProgress(budget('food'), spent).status;
    expect(status(0), BudgetStatus.onTrack);
    expect(status(7999), BudgetStatus.onTrack);
    expect(status(8000), BudgetStatus.nearLimit);
    expect(status(10000), BudgetStatus.nearLimit);
    expect(status(10001), BudgetStatus.over);
  });

  test('counts expenses only, and everything for the overall budget', () {
    CategoryTotal total(String id, int amount, [EntryType? type]) =>
        CategoryTotal(
          type: type ?? EntryType.expense,
          categoryId: id,
          amount: amount,
        );
    final result = budgetProgress(
      [budget('food'), budget('bills'), budget('pets'), budget(null)],
      [
        total('food', 1000),
        total('bills', 9000),
        total('other', 5),
        total('salary', 99999, EntryType.income),
      ],
    );
    expect(
      [for (final p in result) (p.budget.id, p.spent)],
      [('all', 10005), ('bills', 9000), ('food', 1000), ('pets', 0)],
    );
  });

  test('warning level must be a whole percentage', () {
    for (final bad in ['', '0', '101', '-5', '7.5', 'x']) {
      expect(BudgetInputRules.alertThreshold(bad), isNotNull);
    }
    expect(BudgetInputRules.alertThreshold(' 100 '), isNull);
  });
}
