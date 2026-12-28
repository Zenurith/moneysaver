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

  /// What was saved for each wishlist item before this month, by its id.
  /// Savings made this month come from the same income as [left].
  final Map<String, int> savedForWishes;
  MonthMoney({
    required this.income,
    required this.spending,
    required this.billsDue,
    required List<BudgetProgress> budgets,
    Map<String, int> savedForWishes = const {},
  }) : budgets = List.unmodifiable(budgets),
       savedForWishes = Map.unmodifiable(savedForWishes);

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

  /// What [price] still takes from this month, after the savings for [wishId].
  int toPay(int price, String wishId) {
    final saved = savedForWishes[wishId] ?? 0;
    return saved >= price ? 0 : price - saved;
  }

  /// Budgets count the whole price, because buying it adds that to the spending.
  WishVerdict verdict(int price, String wishId) {
    if (overBudget(null, price) > 0) return WishVerdict.wait;
    final rest = toPay(price, wishId);
    if (rest == 0) return WishVerdict.fits;
    // Before payday there is nothing fair to compare with.
    if (income == 0) return WishVerdict.unknown;
    return rest > left ? WishVerdict.wait : WishVerdict.fits;
  }
}
