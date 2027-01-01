import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/wish.dart';
import '../model/wishlist_repository.dart';

class WishlistState {
  /// Null until loaded.
  final List<Wish>? wishes;

  /// When [wishes] were loaded.
  final DateTime? updatedAt;

  /// Whether [wishes] are the copy kept on this device, which can be old.
  final bool fromCopy;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  WishlistState({
    List<Wish>? wishes,
    this.updatedAt,
    this.fromCopy = false,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : wishes = wishes == null ? null : List.unmodifiable(wishes);

  Wish? find(String id) => wishes?.where((w) => w.id == id).firstOrNull;

  /// Whether to say when they were loaded, because newer ones did not load.
  bool get stale => wishes != null && (fromCopy || loadError != null);

  WishlistState copyWith({
    List<Wish>? wishes,
    DateTime? updatedAt,
    bool? fromCopy,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => WishlistState(
    wishes: wishes ?? this.wishes,
    updatedAt: updatedAt ?? this.updatedAt,
    fromCopy: fromCopy ?? this.fromCopy,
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
  final SavedCopy<Loaded<List<Wish>>>? _copy;
  String? _owner;

  /// Changes with the account; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  WishlistPresenter(this._repository, {DateTime Function()? now, this._copy})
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
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Until they are loaded, or instead when there is no connection.
  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null || state.wishes != null || owner != _owner) return;
    emit(
      state.copyWith(wishes: copy.value, updatedAt: copy.at, fromCopy: true),
    );
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final wishes = await _repository.load();
      if (request == _request) {
        final now = _now();
        emit(
          state.copyWith(
            wishes: wishes,
            updatedAt: now,
            fromCopy: false,
            loading: false,
          ),
        );
        unawaited(_copy?.write(_owner!, Loaded(wishes, now)));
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
          amountError(draft.price) ??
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
        amountError(amount) ??
        WishInputRules.categoryId(categoryId) ??
        futureDateError(boughtOn, today: today),
    transactionsChanged: true,
  );

  String? _tooEarly(Wish wish) => wish.stage(today) == WishStage.waiting
      ? 'The waiting time is not over yet'
      : null;

  Future<bool> _change(
    Future<void> Function() action, {
    String? invalid,
    bool transactionsChanged = false,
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
