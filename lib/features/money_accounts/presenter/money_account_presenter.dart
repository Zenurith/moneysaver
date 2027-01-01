import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/money_account.dart';
import '../model/money_account_repository.dart';

class MoneyAccountState {
  /// Null until loaded, or read from the copy on this device.
  final List<MoneyAccount>? accounts;

  /// When [accounts] were loaded.
  final DateTime? updatedAt;

  /// Whether [accounts] are the copy, which can be old. They can be chosen in a
  /// form, but not changed.
  final bool fromCopy;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  MoneyAccountState({
    List<MoneyAccount>? accounts,
    this.updatedAt,
    this.fromCopy = false,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : accounts = accounts == null ? null : List.unmodifiable(accounts);

  /// The accounts to choose from in a form.
  List<MoneyAccount> get choices => accounts ?? const [];

  /// Whether to say when the balances were loaded, because newer ones did not
  /// load.
  bool get stale => accounts != null && (fromCopy || loadError != null);

  int get total => (accounts ?? const []).fold(0, (sum, a) => sum + a.balance);

  MoneyAccountState copyWith({
    List<MoneyAccount>? accounts,
    DateTime? updatedAt,
    bool? fromCopy,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => MoneyAccountState(
    accounts: accounts ?? this.accounts,
    updatedAt: updatedAt ?? this.updatedAt,
    fromCopy: fromCopy ?? this.fromCopy,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

/// Sends [DataChanged] when its transactions changed too, and otherwise
/// [BalancesChanged].
class MoneyAccountPresenter extends Presenter<MoneyAccountState> {
  final MoneyAccountRepository _repository;
  final DateTime Function() _now;
  final SavedCopy<Loaded<List<MoneyAccount>>>? _copy;
  String? _owner;

  /// Changes with the user; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  MoneyAccountPresenter(
    this._repository, {
    DateTime Function()? now,
    this._copy,
  }) : _now = now ?? DateTime.now,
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
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null || state.accounts != null || owner != _owner) return;
    emit(
      state.copyWith(accounts: copy.value, updatedAt: copy.at, fromCopy: true),
    );
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final accounts = await _repository.loadAccounts();
      if (request == _request) {
        final now = _now();
        emit(
          state.copyWith(
            accounts: accounts,
            updatedAt: now,
            fromCopy: false,
            loading: false,
          ),
        );
        unawaited(_copy?.write(_owner!, Loaded(accounts, now)));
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
          amountError(draft.opening, orZero: true),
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
        amountError(amount) ??
        futureDateError(date, today: today),
  );

  Future<bool> deleteTransfer(String id) =>
      _change(() => _repository.deleteTransfer(id));

  /// Makes the balance of the account match what is really in it.
  Future<bool> correct(String accountId, int balance) => _change(
    () => _repository.correct(_newId, accountId, balance: balance, date: today),
    invalid: amountError(balance, orZero: true),
  );

  Future<bool> deleteCorrection(String id) =>
      _change(() => _repository.deleteCorrection(id));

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
      effect(
        transactionsChanged ? const DataChanged() : const BalancesChanged(),
      );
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
