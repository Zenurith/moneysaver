import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/budget.dart';
import '../model/budget_repository.dart';

class BudgetState {
  final DateTime month;

  /// Null until the month has loaded.
  final List<BudgetProgress>? budgets;

  /// When [budgets] were loaded.
  final DateTime? updatedAt;

  /// Whether [budgets] are the copy kept on this device, which can be old.
  final bool fromCopy;
  final bool loading, saving;

  /// [loadError] is about the list; [error] is about the last change.
  final String? loadError, error;
  BudgetState({
    required this.month,
    List<BudgetProgress>? budgets,
    this.updatedAt,
    this.fromCopy = false,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : budgets = budgets == null ? null : List.unmodifiable(budgets);

  /// Whether to say when they were loaded, because newer ones did not load.
  bool get stale => budgets != null && (fromCopy || loadError != null);

  BudgetState copyWith({
    List<BudgetProgress>? budgets,
    DateTime? updatedAt,
    bool? fromCopy,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => BudgetState(
    month: month,
    budgets: budgets ?? this.budgets,
    updatedAt: updatedAt ?? this.updatedAt,
    fromCopy: fromCopy ?? this.fromCopy,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

class BudgetPresenter extends Presenter<BudgetState> {
  final BudgetRepository _repository;
  final DateTime Function() _now;
  final SavedCopy<Loaded<SavedBudgets>>? _copy;
  String? _owner;

  /// Changes with the account; [_request] also changes with every new list.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  BudgetPresenter(this._repository, {DateTime Function()? now, this._copy})
    : _now = now ?? DateTime.now,
      super(BudgetState(month: _monthOf((now ?? DateTime.now)())));

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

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
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Only for the month it is about, and never in place of loaded budgets.
  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null ||
        owner != _owner ||
        state.budgets != null ||
        state.month != copy.value.month) {
      return;
    }
    emit(
      state.copyWith(
        budgets: copy.value.budgets,
        updatedAt: copy.at,
        fromCopy: true,
      ),
    );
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
        final now = _now();
        emit(
          state.copyWith(
            budgets: budgets,
            updatedAt: now,
            fromCopy: false,
            loading: false,
          ),
        );
        if (state.month == _monthOf(now)) {
          final saved = (month: state.month, budgets: budgets);
          unawaited(_copy?.write(_owner!, Loaded(saved, now)));
        }
      }
    } catch (error) {
      if (request != _request) return;
      emit(state.copyWith(loading: false, loadError: () => error.toString()));
      if (state.budgets == null) await _showCopy(_owner!);
    }
  }

  /// Call when an editor opens, so its retries share one new id.
  void beginEditing() {
    if (state.saving) return;
    _newId = newUuid();
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Adds a budget to [month], or changes the one with [id]. Without [month] it
  /// is the month on show.
  Future<bool> save({
    String? id,
    DateTime? month,
    required String? categoryId,
    required int limit,
    required int alertThreshold,
  }) {
    final invalid =
        amountError(limit, name: 'a limit') ??
        BudgetInputRules.alertThreshold('$alertThreshold');
    final draft = BudgetDraft(
      month: month ?? state.month,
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
    final refused = state.fromCopy ? viewOnlyMessage : invalid;
    if (refused != null) {
      emit(state.copyWith(error: () => refused));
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
