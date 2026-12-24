import 'budget.dart';

abstract interface class BudgetRepository {
  /// The month's budgets with what has been spent against each.
  Future<List<BudgetProgress>> load(DateTime month);

  /// Saves a new budget under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe.
  Future<void> add(String id, BudgetDraft draft);

  /// Changes the limit and warning level. The category and month are fixed.
  Future<void> update(String id, BudgetDraft draft);
  Future<void> delete(String id);

  /// Copies budgets that [to] does not have yet. Returns how many [from] has.
  Future<int> copy({required DateTime from, required DateTime to});
}
