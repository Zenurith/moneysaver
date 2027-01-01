import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../model/bill.dart';
import '../model/bill_repository.dart';

class BillState {
  /// Null until loaded.
  final List<Bill>? bills;

  /// When [bills] were loaded.
  final DateTime? updatedAt;

  /// Whether [bills] are the copy kept on this device, which can be old.
  final bool fromCopy;

  /// The bill on show, with its payments once they have loaded.
  final String? openBillId;
  final List<BillPayment>? payments;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  BillState({
    List<Bill>? bills,
    this.updatedAt,
    this.fromCopy = false,
    this.openBillId,
    List<BillPayment>? payments,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : bills = bills == null ? null : List.unmodifiable(bills),
       payments = payments == null ? null : List.unmodifiable(payments);

  Bill? get openBill => bills?.where((b) => b.id == openBillId).firstOrNull;

  /// Whether to say when they were loaded, because newer ones did not load.
  bool get stale => bills != null && (fromCopy || loadError != null);

  BillState copyWith({
    List<Bill>? bills,
    DateTime? updatedAt,
    bool? fromCopy,
    List<BillPayment>? payments,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => BillState(
    bills: bills ?? this.bills,
    updatedAt: updatedAt ?? this.updatedAt,
    fromCopy: fromCopy ?? this.fromCopy,
    openBillId: openBillId,
    payments: payments ?? this.payments,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

/// Sends [DataChanged] when a payment adds or removes a transaction.
class BillPresenter extends Presenter<BillState> {
  final BillRepository _repository;
  final DateTime Function() _now;
  final SavedCopy<Loaded<List<Bill>>>? _copy;
  String? _owner;

  /// Changes with the account; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid();

  BillPresenter(this._repository, {DateTime Function()? now, this._copy})
    : _now = now ?? DateTime.now,
      super(BillState());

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
    emit(BillState());
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Until they are loaded, or instead when there is no connection.
  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null || state.bills != null || owner != _owner) return;
    emit(state.copyWith(bills: copy.value, updatedAt: copy.at, fromCopy: true));
  }

  /// Shows one bill and loads its payments.
  Future<void> openBill(String id) async {
    if (_owner == null || disposed) return;
    emit(
      BillState(
        bills: state.bills,
        updatedAt: state.updatedAt,
        fromCopy: state.fromCopy,
        openBillId: id,
        saving: state.saving,
      ),
    );
    await reload();
  }

  /// Loads the bills, and the payments of the bill on show.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final billId = state.openBillId;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final bills = _repository.loadBills();
      final payments = billId == null
          ? Future<List<BillPayment>?>.value()
          : _repository.loadPayments(billId);
      // Waits for both, so neither failure goes unhandled.
      await Future.wait([bills, payments]);
      final loadedBills = await bills, loadedPayments = await payments;
      if (request == _request) {
        final now = _now();
        emit(
          state.copyWith(
            bills: loadedBills,
            updatedAt: now,
            fromCopy: false,
            payments: loadedPayments,
            loading: false,
          ),
        );
        unawaited(_copy?.write(_owner!, Loaded(loadedBills, now)));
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

  /// Adds a bill, or changes [bill].
  Future<bool> save(BillDraft draft, {Bill? bill}) {
    final date = draft.dueDate;
    final needsDate =
        bill == null ||
        // An ended bill may stay ended.
        (bill.dueDate == null &&
            !bill.ended &&
            draft.repeat != BillRepeat.none);
    final clean = BillDraft(
      name: draft.name.trim(),
      categoryId: draft.categoryId,
      amount: draft.amount,
      repeat: draft.repeat,
      // An unchanged date is left out, so an edit cannot undo a payment made
      // on another device.
      dueDate: date == bill?.dueDate ? null : date,
    );
    return _change(
      () => bill == null
          ? _repository.add(_newId, clean)
          : _repository.update(bill.id, clean),
      invalid:
          BillInputRules.name(draft.name) ??
          amountError(draft.amount) ??
          BillInputRules.categoryId(draft.categoryId) ??
          (needsDate && date == null ? 'Choose a due date' : null),
    );
  }

  /// Stops the due dates and reminders of a bill, and keeps its payments.
  Future<bool> end(String id) => _change(() => _repository.end(id));

  Future<bool> delete(String id) => _change(() => _repository.delete(id));

  /// Pays [bill], as it was when the user chose to pay it.
  Future<bool> pay(
    Bill bill, {
    required int amount,
    required DateTime paidOn,
    String? moneyAccountId,
  }) {
    return _change(
      () => _repository.pay(
        _newId,
        bill,
        amount: amount,
        paidOn: paidOn,
        moneyAccountId: moneyAccountId,
      ),
      invalid: amountError(amount) ?? futureDateError(paidOn, today: today),
      transactionsChanged: true,
    );
  }

  Future<bool> undoPayment(String id) =>
      _change(() => _repository.undoPayment(id), transactionsChanged: true);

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
