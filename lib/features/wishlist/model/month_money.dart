import '../../bills/model/bill.dart';
import '../../budgets/model/budget.dart';

/// Whether a price fits what is left this month.
enum WishVerdict { fits, wait, unknown }

/// Where the current month stands, to weigh a purchase against. Amounts are in
/// minor units.
class MonthMoney {
  final int income, spending;

  /// Unpaid bills due by the end of the month, overdue ones included.
  final int billsDue;
  final List<BudgetProgress> budgets;
  MonthMoney({
    required this.income,
    required this.spending,
    required this.billsDue,
    required List<BudgetProgress> budgets,
  }) : budgets = List.unmodifiable(budgets);

  /// Negative when spending and bills come to more than the income.
  int get left => income - spending - billsDue;

  /// [price] as a percentage of [left], rounded up so it never looks smaller
  /// than it is. Null when there is not enough left.
  int? share(int price) =>
      price > left ? null : (price * 100 + left - 1) ~/ left;

  /// How far spending [price] would take a budget over its limit, or 0. A null
  /// [categoryId] means the budget for all spending.
  int overBudget(String? categoryId, int price) {
    for (final budget in budgets) {
      if (budget.budget.categoryId != categoryId) continue;
      return price > budget.left ? price - budget.left : 0;
    }
    return 0;
  }

  WishVerdict verdict(int price) {
    if (overBudget(null, price) > 0) return WishVerdict.wait;
    // Before payday there is nothing fair to compare with.
    if (income == 0) return WishVerdict.unknown;
    return price > left ? WishVerdict.wait : WishVerdict.fits;
  }
}

/// What [bills] still cost in the month of [today]. A weekly bill counts once
/// for every time it is due.
int billsDueThisMonth(Iterable<Bill> bills, DateTime today) {
  final nextMonth = DateTime(today.year, today.month + 1);
  var total = 0;
  for (final bill in bills) {
    var due = bill.dueDate;
    while (due != null && due.isBefore(nextMonth)) {
      total += bill.amount;
      due = bill.repeat == BillRepeat.weekly
          ? DateTime(due.year, due.month, due.day + 7)
          : null;
    }
  }
  return total;
}
