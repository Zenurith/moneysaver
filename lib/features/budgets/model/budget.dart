import '../../../models/category_total.dart';
import '../../../models/finance.dart';

class Budget {
  final String id;

  /// Null for a budget covering all spending.
  final String? categoryId;
  final int limit;

  /// Percentage of [limit] at which to warn.
  final int alertThreshold;
  const Budget({
    required this.id,
    required this.categoryId,
    required this.limit,
    required this.alertThreshold,
  });
}

class BudgetDraft {
  final DateTime month;
  final String? categoryId;
  final int limit, alertThreshold;
  const BudgetDraft({
    required this.month,
    required this.categoryId,
    required this.limit,
    required this.alertThreshold,
  });
}

enum BudgetStatus { onTrack, nearLimit, over }

class BudgetProgress {
  final Budget budget;
  final int spent;
  const BudgetProgress(this.budget, this.spent);

  /// Negative when the budget is exceeded.
  int get left => budget.limit - spent;

  /// Compared in whole numbers, so there is no rounding at the boundary.
  BudgetStatus get status => left < 0
      ? BudgetStatus.over
      : spent * 100 >= budget.limit * budget.alertThreshold
      ? BudgetStatus.nearLimit
      : BudgetStatus.onTrack;
}

/// The budgets of a month, as kept on this device.
typedef SavedBudgets = ({DateTime month, List<BudgetProgress> budgets});

/// A month's budgets, the overall one first and then the most used.
List<BudgetProgress> budgetProgress(
  List<Budget> budgets,
  List<CategoryTotal> totals,
) {
  final spending = totals.where((total) => total.type == EntryType.expense);
  int spentOn(String? categoryId) => spending
      .where((t) => categoryId == null || t.categoryId == categoryId)
      .fold(0, (sum, total) => sum + total.amount);
  return [
    for (final budget in budgets)
      BudgetProgress(budget, spentOn(budget.categoryId)),
  ]..sort((a, b) {
    if (a.budget.categoryId == null) return -1;
    if (b.budget.categoryId == null) return 1;
    return (b.spent / b.budget.limit).compareTo(a.spent / a.budget.limit);
  });
}

abstract final class BudgetInputRules {
  static String? limit(String? value) => minorUnits(value ?? '') == null
      ? 'Enter a limit above zero, like 500'
      : null;

  static String? alertThreshold(String? value) {
    final percent = int.tryParse((value ?? '').trim());
    return percent == null || percent < 1 || percent > 100
        ? 'Enter a whole number from 1 to 100'
        : null;
  }
}
