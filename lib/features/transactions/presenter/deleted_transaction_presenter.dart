import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../model/deleted_transaction.dart';

class DeletedTransactionState {
  /// Null until loaded.
  final List<DeletedTransaction>? items;
  final bool loading, saving;

  /// [loadError] is about the list; [error] is about the last change.
  final String? loadError, error;
  DeletedTransactionState({
    List<DeletedTransaction>? items,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : items = items == null ? null : List.unmodifiable(items);

  DeletedTransactionState copyWith({
    List<DeletedTransaction>? items,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => DeletedTransactionState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

/// Sends [DataChanged] when a transaction is restored.
class DeletedTransactionPresenter extends Presenter<DeletedTransactionState> {
  final DeletedTransactionRepository _repository;
  String? _owner;

  /// Changes with the user; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  DeletedTransactionPresenter(this._repository)
    : super(DeletedTransactionState());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _request++;
    emit(DeletedTransactionState());
    // Also erases what was deleted too long ago.
    if (owner != null) await reload();
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(
      state.copyWith(loading: true, loadError: () => null, error: () => null),
    );
    try {
      final items = await _repository.load();
      if (request != _request) return;
      emit(state.copyWith(items: items, loading: false));
    } catch (error) {
      if (request != _request) return;
      emit(state.copyWith(loading: false, loadError: () => error.toString()));
    }
  }

  Future<bool> restore(String id) =>
      _change(() => _repository.restore(id), restored: true);

  /// Deletes one for good.
  Future<bool> erase(String id) => _change(() => _repository.erase(id));
  Future<bool> eraseAll() => _change(_repository.eraseAll);

  Future<bool> _change(
    Future<void> Function() action, {
    bool restored = false,
  }) async {
    if (_owner == null || state.saving || disposed) return false;
    final generation = _generation;
    emit(state.copyWith(saving: true, error: () => null));
    try {
      await action();
      if (generation != _generation || disposed) return false;
      emit(state.copyWith(saving: false));
      if (restored) effect(const DataChanged());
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
