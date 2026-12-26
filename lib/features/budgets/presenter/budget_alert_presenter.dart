import '../../../core/presentation/presenter.dart';
import '../model/budget.dart';
import '../model/budget_alert.dart';
import '../model/budget_alert_repository.dart';
import '../model/budget_repository.dart';

/// Alerts once when a budget of the current month reaches its warning level,
/// and once when it goes over, whichever month the tabs show.
///
/// The state is the last known level of each budget near or over its limit, or
/// null until loaded.
class BudgetAlertPresenter extends Presenter<Map<String, BudgetStatus>?> {
  final BudgetRepository _budgets;
  final BudgetAlertRepository _alerts;
  final DateTime Function() _now;
  String? _owner;

  /// Until it is known whether someone is signed in, shown alerts stay.
  bool _ownerKnown = false;
  bool _enabled = false, _hideAll = false;

  /// Null until the categories have loaded.
  Map<String, String>? _categoryNames;
  bool _checking = false, _checkAgain = false;

  BudgetAlertPresenter(this._budgets, this._alerts, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(null);

  /// Signing out hides the alerts.
  Future<void> setAccount(String? owner) async {
    if (_ownerKnown && _owner == owner) return;
    if (_ownerKnown || owner == null) _hideAll = true;
    _ownerKnown = true;
    _owner = owner;
    _categoryNames = null;
    emit(null);
    await check();
  }

  Future<void> setEnabled(bool enabled) async {
    if (_enabled == enabled) return;
    _enabled = enabled;
    if (enabled) await check();
  }

  /// Names by category id.
  Future<void> setCategoryNames(Map<String, String> names) async {
    final first = _categoryNames == null;
    _categoryNames = names;
    if (first) await check();
  }

  /// Runs one check at a time. A change during a check runs another, so no
  /// alert is shown twice and the latest spending always counts.
  Future<void> check() async {
    if (_checking) {
      _checkAgain = true;
      return;
    }
    _checking = true;
    try {
      do {
        _checkAgain = false;
        try {
          await _check();
        } catch (_) {
          // Nothing the user did failed, and the next change tries again.
        }
      } while (_checkAgain && !disposed);
    } finally {
      _checking = false;
    }
  }

  Future<void> _check() async {
    if (!_alerts.supported || disposed) return;
    if (_hideAll) {
      await _alerts.hideAll();
      _hideAll = false;
    }
    final owner = _owner;
    bool stopped() =>
        disposed || !_enabled || _owner != owner || _categoryNames == null;
    if (owner == null || stopped()) return;

    final known = state ?? await _alerts.loadLevels(owner);
    final now = _now();
    final budgets = await _budgets.load(DateTime(now.year, now.month));
    if (stopped()) return;
    final levels = {
      for (final progress in budgets)
        if (progress.status != BudgetStatus.onTrack)
          progress.budget.id: progress.status,
    };
    int rank(BudgetStatus? status) => (status ?? BudgetStatus.onTrack).index;

    final risen = [
      for (final progress in budgets)
        if (progress.status.index > rank(known[progress.budget.id])) progress,
    ];
    // Not remembered as shown, so they still come once the phone allows them.
    if (risen.isNotEmpty && !await _alerts.allowed()) return;
    for (final MapEntry(key: id, value: status) in known.entries) {
      if (status.index > rank(levels[id])) await _alerts.hide(id);
    }
    for (final progress in risen) {
      if (stopped()) return;
      await _alerts.show(
        BudgetAlert.of(progress, _categoryNames![progress.budget.categoryId]),
      );
    }
    if (stopped()) return;
    emit(Map.unmodifiable(levels));
    final changed =
        known.length != levels.length ||
        levels.entries.any((level) => known[level.key] != level.value);
    if (changed) await _alerts.saveLevels(owner, levels);
  }
}
