import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../../../models/ids.dart';
import '../model/savings_goal.dart';
import '../model/savings_repository.dart';

class SavingsState {
  /// Null until loaded.
  final List<SavingsGoal>? goals;

  /// The goal on show, with its entries once they have loaded.
  final String? openGoalId;
  final List<SavingsEntry>? entries;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  SavingsState({
    List<SavingsGoal>? goals,
    this.openGoalId,
    List<SavingsEntry>? entries,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : goals = goals == null ? null : List.unmodifiable(goals),
       entries = entries == null ? null : List.unmodifiable(entries);

  SavingsGoal? get openGoal =>
      goals?.where((goal) => goal.id == openGoalId).firstOrNull;

  /// The goal of a wishlist item.
  SavingsGoal? goalFor(String wishId) =>
      goals?.where((goal) => goal.wishId == wishId).firstOrNull;

  int get totalSaved => (goals ?? const []).fold(0, (sum, g) => sum + g.saved);

  SavingsState copyWith({
    List<SavingsGoal>? goals,
    List<SavingsEntry>? entries,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => SavingsState(
    goals: goals ?? this.goals,
    openGoalId: openGoalId,
    entries: entries ?? this.entries,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

class SavingsPresenter extends Presenter<SavingsState> {
  final SavingsRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Changes with the account; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  /// The goal that the last deposit may have completed. Only the goals loaded
  /// after it can tell, because another device may have changed the amount.
  String? _mayBeReached;

  SavingsPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(SavingsState());

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _request++;
    _newId = newUuid();
    _mayBeReached = null;
    emit(SavingsState());
    if (owner != null) await reload();
  }

  /// Shows one goal and loads its entries.
  Future<void> openGoal(String id) async {
    if (_owner == null || disposed) return;
    emit(
      SavingsState(goals: state.goals, openGoalId: id, saving: state.saving),
    );
    await reload();
  }

  /// Loads the goals, and the entries of the goal on show.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final goalId = state.openGoalId;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final goals = _repository.loadGoals();
      final entries = goalId == null
          ? Future<List<SavingsEntry>?>.value()
          : _repository.loadEntries(goalId);
      // Waits for both, so neither failure goes unhandled.
      await Future.wait([goals, entries]);
      final loadedGoals = await goals, loadedEntries = await entries;
      if (request == _request) {
        emit(
          state.copyWith(
            goals: loadedGoals,
            entries: loadedEntries,
            loading: false,
          ),
        );
        _announceReached();
      }
    } catch (error) {
      if (request == _request) {
        emit(state.copyWith(loading: false, loadError: () => error.toString()));
      }
    }
  }

  void _announceReached() {
    if (_mayBeReached == null || state.saving) return;
    final goal = state.goals
        ?.where((goal) => goal.id == _mayBeReached)
        .firstOrNull;
    _mayBeReached = null;
    if (goal != null && goal.reached) {
      effect(GoalReached(name: goal.name, saved: goal.saved));
    }
  }

  /// Call when an editor opens, so its retries share one new id.
  void beginEditing() {
    if (state.saving) return;
    _newId = newUuid();
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Adds a goal, or changes the one with [id].
  Future<bool> saveGoal(SavingsGoalDraft draft, {String? id}) {
    final clean = SavingsGoalDraft(
      name: draft.name.trim(),
      target: draft.target,
      targetDate: draft.targetDate,
    );
    return _change(
      () => id == null
          ? _repository.addGoal(_newId, clean)
          : _repository.updateGoal(id, clean),
      invalid: SavingsInputRules.name(draft.name) ?? _amount(draft.target),
    );
  }

  /// Starts a goal for a wishlist item. It gets the id of the item.
  Future<bool> saveForWish(
    String wishId, {
    required String name,
    required int price,
  }) => _change(
    () => _repository.addGoalForWish(wishId, name: name, target: price),
  );

  Future<bool> deleteGoal(String id) =>
      _change(() => _repository.deleteGoal(id));

  /// Adds money to the goal on show, or takes some out. The database checks
  /// that there is enough, because another device may have changed it.
  Future<bool> addEntry(SavingsType type, int amount, DateTime date) async {
    final goalId = state.openGoalId;
    if (goalId == null || state.saving) return false;
    final goal = state.openGoal;
    // Set first: the goals may load again before this method continues.
    _mayBeReached = type == SavingsType.deposit && goal != null && !goal.reached
        ? goalId
        : null;
    final saved = await _change(
      () => _repository.addEntry(
        _newId,
        SavingsEntryDraft(
          goalId: goalId,
          type: type,
          amount: amount,
          date: date,
        ),
      ),
      invalid: _amount(amount),
    );
    if (!saved) _mayBeReached = null;
    return saved;
  }

  Future<bool> deleteEntry(String id) =>
      _change(() => _repository.deleteEntry(id));

  static String? _amount(int amount) => amount <= 0 || amount > 100000000000
      ? 'Enter an amount up to 1,000,000,000.00'
      : null;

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
      effect(const DataChanged());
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
