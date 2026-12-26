import 'budget.dart';
import 'budget_alert.dart';

/// Budget alerts on this device, and which ones have been shown.
abstract interface class BudgetAlertRepository {
  /// False on devices without notifications, such as in a browser.
  bool get supported;

  /// Whether the device lets the app show notifications.
  Future<bool> allowed();

  /// The last known level of each budget near or over its limit. Empty for an
  /// account that was not the last one used here.
  Future<Map<String, BudgetStatus>> loadLevels(String accountId);
  Future<void> saveLevels(String accountId, Map<String, BudgetStatus> levels);

  /// Shows [alert], replacing an earlier one for the same budget.
  Future<void> show(BudgetAlert alert);
  Future<void> hide(String budgetId);
  Future<void> hideAll();
}
