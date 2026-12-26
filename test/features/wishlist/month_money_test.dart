import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/wishlist/model/month_money.dart';

void main() {
  MonthMoney month({
    int income = 1000,
    int spending = 0,
    int billsDue = 0,
    Map<String?, int> budgetsLeft = const {},
  }) => MonthMoney(
    income: income,
    spending: spending,
    billsDue: billsDue,
    budgets: [
      for (final MapEntry(key: id, value: left) in budgetsLeft.entries)
        BudgetProgress(
          Budget(id: '$id', categoryId: id, limit: 500, alertThreshold: 80),
          500 - left,
        ),
    ],
  );

  test('bills still due come off what is left', () {
    final money = month(spending: 300, billsDue: 500);
    expect(money.left, 200);
    expect(money.share(200), 100);
    expect(money.share(1), 1, reason: 'rounded up');
    expect(money.share(201), isNull);
    expect(money.verdict(200), WishVerdict.fits);
    expect(money.verdict(201), WishVerdict.wait);
  });

  test('nothing left never divides by zero', () {
    expect(month(spending: 1000).share(1), isNull);
    expect(month(spending: 1500).share(1), isNull);
    expect(month(spending: 1000).verdict(1), WishVerdict.wait);
  });

  test('no income gives no verdict, unless a budget breaks', () {
    expect(month(income: 0).verdict(1), WishVerdict.unknown);
    final budgeted = month(income: 0, budgetsLeft: {null: 100});
    expect(budgeted.verdict(100), WishVerdict.unknown);
    expect(budgeted.verdict(101), WishVerdict.wait);
  });

  test('measures each budget by itself, even when already over', () {
    final money = month(budgetsLeft: {null: 400, 'food': -50});
    expect(money.overBudget(null, 400), 0);
    expect(money.overBudget(null, 450), 50);
    expect(money.overBudget('food', 10), 60);
    expect(money.overBudget('other', 9999), 0);
  });
}
