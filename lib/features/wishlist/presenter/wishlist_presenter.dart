import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../../../models/ids.dart';
import '../model/wish.dart';
import '../model/wishlist_repository.dart';

class WishlistState {
  /// Null until loaded.
  final List<Wish>? wishes;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  WishlistState({
    List<Wish>? wishes,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : wishes = wishes == null ? null : List.unmodifiable(wishes);

  Wish? find(String id) => wishes?.where((w) => w.id == id).firstOrNull;

  WishlistState copyWith({
    List<Wish>? wishes,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => WishlistState(
    wishes: wishes ?? this.wishes,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

/// Sends [DataChanged] when buying an item adds a transaction.
class WishlistPresenter extends Presenter<WishlistState> {
  final WishlistRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Changes with the account; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  WishlistPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(WishlistState());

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
    emit(WishlistState());
    if (owner != null) await reload();
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final wishes = await _repository.load();
      if (request == _request) {
        emit(state.copyWith(wishes: wishes, loading: false));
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

  /// Adds an item, or changes [wish].
  Future<bool> save(WishDraft draft, {Wish? wish}) {
    final clean = WishDraft(
      name: draft.name.trim(),
      price: draft.price,
      reason: draft.reason.trim(),
      kind: draft.kind,
      waitDays: draft.waitDays,
      mood: draft.mood,
    );
    return _change(
      () => wish == null
          ? _repository.add(_newId, clean, addedOn: today)
          : _repository.update(wish.id, clean),
      invalid:
          WishInputRules.name(draft.name) ??
          _amount(draft.price) ??
          WishInputRules.reason(draft.reason) ??
          (WishInputRules.waitChoices.contains(draft.waitDays)
              ? null
              : 'Choose how long to wait'),
    );
  }

  Future<bool> delete(String id) => _change(() => _repository.delete(id));

  Future<bool> skip(Wish wish, {bool deleteGoal = false}) => _change(
    () => _repository.skip(wish.id, deleteGoal: deleteGoal),
    invalid: _tooEarly(wish),
  );

  /// Answers "Was it worth it?", or changes the answer.
  Future<bool> review(String id, WishWorth worth) =>
      _change(() => _repository.review(id, worth));

  Future<bool> buy(
    Wish wish, {
    required String categoryId,
    required int amount,
    required DateTime boughtOn,
    String? moneyAccountId,
    bool deleteGoal = false,
  }) => _change(
    () => _repository.buy(
      _newId,
      wish.id,
      categoryId: categoryId,
      amount: amount,
      boughtOn: boughtOn,
      moneyAccountId: moneyAccountId,
      deleteGoal: deleteGoal,
    ),
    invalid:
        _tooEarly(wish) ??
        _amount(amount) ??
        WishInputRules.categoryId(categoryId) ??
        (boughtOn.isAfter(today) ? 'Choose today or an earlier date' : null),
    transactionsChanged: true,
  );

  String? _tooEarly(Wish wish) => wish.stage(today) == WishStage.waiting
      ? 'The waiting time is not over yet'
      : null;

  static String? _amount(int amount) => amount <= 0 || amount > 100000000000
      ? 'Enter an amount up to 1,000,000,000.00'
      : null;

  Future<bool> _change(
    Future<void> Function() action, {
    String? invalid,
    bool transactionsChanged = false,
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
      if (transactionsChanged) effect(const DataChanged());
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
