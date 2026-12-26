import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../../../models/ids.dart';
import '../model/money_account.dart';
import '../model/money_account_repository.dart';

class MoneyAccountState {
  /// Null until loaded.
  final List<MoneyAccount>? accounts;
  final List<MoneyTransfer>? transfers;
  final List<MoneyCorrection>? corrections;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  MoneyAccountState({
    List<MoneyAccount>? accounts,
    List<MoneyTransfer>? transfers,
    List<MoneyCorrection>? corrections,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : accounts = accounts == null ? null : List.unmodifiable(accounts),
       transfers = transfers == null ? null : List.unmodifiable(transfers),
       corrections = corrections == null
           ? null
           : List.unmodifiable(corrections);

  int get total => (accounts ?? const []).fold(0, (sum, a) => sum + a.balance);

  MoneyAccountState copyWith({
    List<MoneyAccount>? accounts,
    List<MoneyTransfer>? transfers,
    List<MoneyCorrection>? corrections,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => MoneyAccountState(
    accounts: accounts ?? this.accounts,
    transfers: transfers ?? this.transfers,
    corrections: corrections ?? this.corrections,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

class MoneyAccountPresenter extends Presenter<MoneyAccountState> {
  final MoneyAccountRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Changes with the user; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  MoneyAccountPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(MoneyAccountState());

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  /// [owner] is the signed-in user, as in every presenter.
  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _request++;
    _newId = newUuid();
    emit(MoneyAccountState());
    if (owner != null) await reload();
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final accounts = _repository.loadAccounts();
      final transfers = _repository.loadTransfers();
      final corrections = _repository.loadCorrections();
      // Waits for all three, so no failure goes unhandled.
      await Future.wait([accounts, transfers, corrections]);
      final loadedAccounts = await accounts, loadedTransfers = await transfers;
      final loadedCorrections = await corrections;
      if (request == _request) {
        emit(
          state.copyWith(
            accounts: loadedAccounts,
            transfers: loadedTransfers,
            corrections: loadedCorrections,
            loading: false,
          ),
        );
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

  /// Adds an account, or changes the one with [id].
  Future<bool> save(MoneyAccountDraft draft, {String? id}) {
    final clean = MoneyAccountDraft(
      name: draft.name.trim(),
      kind: draft.kind,
      opening: draft.opening,
    );
    return _change(
      () => id == null
          ? _repository.addAccount(_newId, clean)
          : _repository.updateAccount(id, clean),
      invalid:
          MoneyAccountInputRules.name(draft.name) ??
          (draft.opening < 0 || draft.opening > 100000000000 ? _tooMuch : null),
    );
  }

  Future<bool> delete(String id) =>
      _change(() => _repository.deleteAccount(id), transactionsChanged: true);

  Future<bool> transfer({
    required String? fromId,
    required String? toId,
    required int amount,
    required DateTime date,
  }) => _change(
    () => _repository.addTransfer(
      _newId,
      MoneyTransferDraft(
        fromId: fromId!,
        toId: toId!,
        amount: amount,
        date: date,
      ),
    ),
    invalid:
        MoneyAccountInputRules.transfer(fromId, toId) ??
        (amount <= 0 || amount > 100000000000 ? _tooMuch : null) ??
        (date.isAfter(today) ? 'Choose today or an earlier date' : null),
  );

  Future<bool> deleteTransfer(String id) =>
      _change(() => _repository.deleteTransfer(id));

  /// Makes the balance of the account match what is really in it.
  Future<bool> correct(String accountId, int balance) => _change(
    () => _repository.correct(_newId, accountId, balance: balance, date: today),
    invalid: balance < 0 || balance > 100000000000 ? _tooMuch : null,
  );

  Future<bool> deleteCorrection(String id) =>
      _change(() => _repository.deleteCorrection(id));

  static const _tooMuch = 'Enter an amount up to 1,000,000,000.00';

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
