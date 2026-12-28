import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/wishlist/model/month_money.dart';

void main() {
  MonthMoney month({
    int income = 1000,
    int spending = 0,
    int billsDue = 0,
    Map<String?, int> budgetsLeft = const {},
    int saved = 0,
  }) => MonthMoney(
    income: income,
    spending: spending,
    billsDue: billsDue,
    savedForWishes: {'w': saved},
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
    expect(money.verdict(200, 'w'), WishVerdict.fits);
    expect(money.verdict(201, 'w'), WishVerdict.wait);
  });

  test('nothing left never divides by zero', () {
    expect(month(spending: 1000).share(1), isNull);
    expect(month(spending: 1500).share(1), isNull);
    expect(month(spending: 1000).verdict(1, 'w'), WishVerdict.wait);
  });

  test('no income gives no verdict, unless a budget breaks', () {
    expect(month(income: 0).verdict(1, 'w'), WishVerdict.unknown);
    final budgeted = month(income: 0, budgetsLeft: {null: 100});
    expect(budgeted.verdict(100, 'w'), WishVerdict.unknown);
    expect(budgeted.verdict(101, 'w'), WishVerdict.wait);
  });

  test('savings for the item come off its price, but not off budgets', () {
    final money = month(spending: 900, saved: 400);
    expect(money.toPay(500, 'w'), 100);
    expect(money.verdict(500, 'w'), WishVerdict.fits);
    expect(money.verdict(501, 'w'), WishVerdict.wait);
    expect(money.verdict(500, 'another'), WishVerdict.wait);
    final budgeted = month(saved: 400, budgetsLeft: {null: 300});
    expect(budgeted.verdict(301, 'w'), WishVerdict.wait);
  });

  test('an item that is fully saved for fits any month', () {
    expect(month(spending: 1500, saved: 400).toPay(300, 'w'), 0);
    expect(
      month(spending: 1500, saved: 400).verdict(400, 'w'),
      WishVerdict.fits,
    );
    expect(month(income: 0, saved: 400).verdict(400, 'w'), WishVerdict.fits);
  });

  test('measures each budget by itself, even when already over', () {
    final money = month(budgetsLeft: {null: 400, 'food': -50});
    expect(money.overBudget(null, 400), 0);
    expect(money.overBudget(null, 450), 50);
    expect(money.overBudget('food', 10), 60);
    expect(money.overBudget('other', 9999), 0);
  });
}
