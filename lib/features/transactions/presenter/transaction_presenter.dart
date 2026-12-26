import 'dart:async';
import 'dart:math';

import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/transaction.dart';
import '../model/transaction_repository.dart';

class TransactionState {
  final List<Transaction> items;
  final TransactionFilter filter;
  final bool loading, loadingMore, hasMore, saving;

  /// [loadError] is about the list; [error] is about the last save or delete.
  final String? loadError, error;
  TransactionState({
    List<Transaction> items = const [],
    this.filter = const TransactionFilter(),
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : items = List.unmodifiable(items);

  TransactionState copyWith({
    List<Transaction>? items,
    TransactionFilter? filter,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => TransactionState(
    items: items ?? this.items,
    filter: filter ?? this.filter,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    hasMore: hasMore ?? this.hasMore,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

class TransactionPresenter extends Presenter<TransactionState> {
  static const pageSize = 50;

  /// Supabase returns at most 1,000 rows per request by default.
  static const _maxReload = 500;

  final TransactionRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Changes with the account; [_request] also changes with every new list.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  TransactionPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(TransactionState());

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
    emit(
      TransactionState(
        filter: TransactionFilter(month: DateTime(today.year, today.month)),
      ),
    );
    if (owner != null) await _load(pageSize);
  }

  Future<void> setFilter(TransactionFilter filter) async {
    if (_owner == null || disposed) return;
    emit(state.copyWith(filter: filter, items: [], hasMore: false));
    await _load(pageSize);
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    await _load(max(pageSize, min(state.items.length, _maxReload)));
  }

  Future<void> _load(int limit) async {
    final request = ++_request;
    emit(
      state.copyWith(loading: true, loadingMore: false, loadError: () => null),
    );
    try {
      final page = await _repository.load(
        state.filter,
        offset: 0,
        limit: limit,
      );
      if (request != _request) return;
      emit(
        state.copyWith(
          items: page.items,
          hasMore: page.hasMore,
          loading: false,
        ),
      );
    } catch (error) {
      if (request != _request) return;
      emit(state.copyWith(loading: false, loadError: () => error.toString()));
    }
  }

  Future<void> loadMore() async {
    if (_owner == null ||
        disposed ||
        state.loading ||
        state.loadingMore ||
        !state.hasMore) {
      return;
    }
    final request = _request;
    emit(state.copyWith(loadingMore: true, loadError: () => null));
    try {
      final page = await _repository.load(
        state.filter,
        offset: state.items.length,
        limit: pageSize,
      );
      if (request != _request) return;
      final known = {for (final item in state.items) item.id};
      emit(
        state.copyWith(
          items: [
            ...state.items,
            // Rows shift between pages when another device adds one.
            for (final item in page.items)
              if (!known.contains(item.id)) item,
          ],
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } catch (error) {
      if (request != _request) return;
      emit(
        state.copyWith(loadingMore: false, loadError: () => error.toString()),
      );
    }
  }

  /// Call when an editor opens, so its retries share one new id.
  void beginEditing() {
    if (state.saving) return;
    _newId = newUuid();
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Adds a transaction, or changes the one with [id].
  Future<bool> save(TransactionDraft draft, {String? id}) {
    final note = draft.note.trim();
    final invalid = draft.amount <= 0 || draft.amount > 100000000000
        ? 'Enter an amount up to 1,000,000,000.00'
        : TransactionInputRules.categoryId(draft.categoryId) ??
              TransactionInputRules.note(note);
    final clean = TransactionDraft(
      type: draft.type,
      categoryId: draft.categoryId,
      amount: draft.amount,
      date: draft.date,
      note: note,
      moneyAccountId: draft.moneyAccountId,
    );
    return _change(
      invalid,
      () => id == null
          ? _repository.add(_newId, clean)
          : _repository.update(id, clean),
      savedOn: draft.date,
    );
  }

  Future<bool> delete(String id) => _change(null, () => _repository.delete(id));

  Future<bool> _change(
    String? invalid,
    Future<void> Function() action, {
    DateTime? savedOn,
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
      effect(DataChanged(month: savedOn));
      final month = state.filter.month;
      // Follow a saved transaction to its month so it does not seem lost.
      unawaited(
        savedOn != null && month != null && periodOf(month) != periodOf(savedOn)
            ? setFilter(
                state.filter.copyWith(
                  month: () => DateTime(savedOn.year, savedOn.month),
                ),
              )
            : reload(),
      );
      return true;
    } catch (error) {
      if (generation == _generation) {
        emit(state.copyWith(saving: false, error: () => error.toString()));
      }
      return false;
    }
  }
}
