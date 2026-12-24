import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/budget.dart';
import '../model/budget_repository.dart';

class BudgetState {
  final DateTime month;

  /// Null until the month has loaded.
  final List<BudgetProgress>? budgets;
  final bool loading, saving;

  /// [loadError] is about the list; [error] is about the last change.
  final String? loadError, error;
  BudgetState({
    required this.month,
    List<BudgetProgress>? budgets,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : budgets = budgets == null ? null : List.unmodifiable(budgets);

  BudgetState copyWith({
    List<BudgetProgress>? budgets,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => BudgetState(
    month: month,
    budgets: budgets ?? this.budgets,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

class BudgetPresenter extends Presenter<BudgetState> {
  final BudgetRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Changes with the account; [_request] also changes with every new list.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  BudgetPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(BudgetState(month: _monthOf((now ?? DateTime.now)())));

  static DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

  DateTime get previousMonth =>
      DateTime(state.month.year, state.month.month - 1);

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _request++;
    _newId = newUuid();
    emit(BudgetState(month: _monthOf(_now())));
    if (owner != null) await reload();
  }

  Future<void> showMonth(DateTime month) async {
    if (_owner == null || state.saving || disposed) return;
    emit(BudgetState(month: _monthOf(month)));
    await reload();
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final budgets = await _repository.load(state.month);
      if (request == _request) {
        emit(state.copyWith(budgets: budgets, loading: false));
      }
    } catch (error) {
      if (request == _request) {
        emit(state.copyWith(loading: false, loadError: () => error.toString()));
      }
    }
  }

  /// Call when an editor opens, so its retries share one new id.
  void beginEditing() {
    if (state.saving) return;
    _newId = newUuid();
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Adds a budget to the month on show, or changes the one with [id].
  Future<bool> save({
    String? id,
    required String? categoryId,
    required int limit,
    required int alertThreshold,
  }) {
    final invalid = limit <= 0 || limit > 100000000000
        ? 'Enter a limit up to 1,000,000,000.00'
        : BudgetInputRules.alertThreshold('$alertThreshold');
    final draft = BudgetDraft(
      month: state.month,
      categoryId: categoryId,
      limit: limit,
      alertThreshold: alertThreshold,
    );
    return _change(
      () => id == null
          ? _repository.add(_newId, draft)
          : _repository.update(id, draft),
      invalid: invalid,
    );
  }

  Future<bool> delete(String id) => _change(() => _repository.delete(id));

  Future<bool> copyPreviousMonth() => _change(() async {
    final from = previousMonth;
    if (await _repository.copy(from: from, to: state.month) == 0) {
      throw AppFailure('There are no budgets in ${monthLabel(from)} to copy.');
    }
  });

  Future<bool> _change(
    Future<void> Function() action, {
    String? invalid,
  }) async {
    if (_owner == null || state.saving || disposed) return false;
    if (invalid != null) {
      emit(state.copyWith(error: () => invalid));
      return false;
    }
    final generation = _generation;
    emit(state.copyWith(saving: true, error: () => null));
    try {
      await action();
      if (generation != _generation || disposed) return false;
      _newId = newUuid();
      emit(state.copyWith(saving: false));
      effect(DataChanged(month: state.month));
      unawaited(reload());
      return true;
    } catch (error) {
      if (generation == _generation) {
        emit(state.copyWith(saving: false, error: () => error.toString()));
      }
      return false;
    }
  }
}
