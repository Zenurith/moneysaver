import 'budget.dart';

/// Shown on the phone when a budget gets close to its limit or goes over.
class BudgetAlert {
  final String budgetId, title;
  const BudgetAlert(this.budgetId, this.title);

  /// Leaves out amounts, because notifications can be read on the lock screen.
  /// [name] is the category, or null for the budget for all spending.
  factory BudgetAlert.of(BudgetProgress progress, String? name) {
    final budget = progress.budget;
    final which = budget.categoryId == null
        ? 'your budget for all spending'
        : name == null
        ? 'one of your budgets'
        : 'your $name budget';
    return BudgetAlert(
      budget.id,
      progress.status == BudgetStatus.over
          ? 'You are over $which'
          : 'You have reached ${budget.alertThreshold}% of $which',
    );
  }
}
