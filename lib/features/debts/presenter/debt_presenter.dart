import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../../reports/model/report.dart';
import '../../reports/model/report_repository.dart';
import '../model/debt.dart';
import '../model/debt_repository.dart';

/// What a usual month leaves, to compare the extra payment with.
sealed class UsualMonth {
  const UsualMonth();
}

class UsualMonthLoading extends UsualMonth {
  const UsualMonthLoading();
}

class UsualMonthFailed extends UsualMonth {
  const UsualMonthFailed();
}

/// There is no full month with income yet.
class UsualMonthUnknown extends UsualMonth {
  const UsualMonthUnknown();
}

class UsualMonthLeaves extends UsualMonth {
  /// Average income minus spending, in minor units. Payments of bills are
  /// spending, so what the debts cost now is already taken off.
  final int amount;
  const UsualMonthLeaves(this.amount);
}

class DebtState {
  /// Null until loaded.
  final List<Debt>? debts;

  /// When [debts] were loaded.
  final DateTime? updatedAt;

  /// Whether [debts] are the copy kept on this device, which can be old.
  final bool fromCopy;

  /// The debt on show, with its payments once they have loaded.
  final String? openDebtId;
  final List<DebtPayment>? payments;

  /// What the user could pay on top each month. Never saved.
  final int extra;

  /// Whether the user asked to move the payments of finished debts to the next
  /// one. Never saved.
  final bool moveFinished;

  /// The debt chosen to get the extra first. Null for the highest interest.
  final String? firstId;
  final UsualMonth usual;
  final bool loading, saving;

  /// [loadError] is about loading; [error] is about the last change.
  final String? loadError, error;
  DebtState({
    List<Debt>? debts,
    this.updatedAt,
    this.fromCopy = false,
    this.openDebtId,
    List<DebtPayment>? payments,
    this.extra = 0,
    this.moveFinished = false,
    this.firstId,
    this.usual = const UsualMonthLoading(),
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : debts = debts == null ? null : List.unmodifiable(debts),
       payments = payments == null ? null : List.unmodifiable(payments);

  Debt? get openDebt => debts?.where((d) => d.id == openDebtId).firstOrNull;

  late final List<Debt> unpaid = [
    for (final debt in debts ?? const <Debt>[])
      if (!debt.paidOff) debt,
  ];
  late final List<Debt> paidOff = [
    for (final debt in debts ?? const <Debt>[])
      if (debt.paidOff) debt,
  ];
  int get totalOwed => unpaid.fold(0, (sum, debt) => sum + debt.owed);

  /// Whether [totalOwed] includes a debt with estimated interest.
  bool get estimated => unpaid.any((debt) => debt.estimated);

  /// The debts with a monthly payment, in the order they get the extra.
  late final List<Debt> planned = DebtPlan.order(unpaid, first: firstId);

  /// Still owed, but without a monthly payment, so left out of the plans.
  bool get hasUnplanned => planned.length < unpaid.length;

  late final DebtPlan plan = DebtPlan(unpaid);

  /// Whether there is another debt that a finished payment can move to.
  bool get canMoveFinished => planned.length > 1;

  /// Whether the user chose anything that pays the debts off faster.
  bool get faster => extra > 0 || movesFinished;
  bool get movesFinished => moveFinished && canMoveFinished;
  late final DebtPlan fasterPlan = !faster
      ? plan
      : DebtPlan(
          unpaid,
          extra: extra,
          moveFinished: movesFinished,
          first: firstId,
        );

  /// Whether to say when they were loaded, because newer ones did not load.
  bool get stale => debts != null && (fromCopy || loadError != null);

  DebtState copyWith({
    List<Debt>? debts,
    DateTime? updatedAt,
    bool? fromCopy,
    List<DebtPayment>? Function()? payments,
    int? extra,
    bool? moveFinished,
    String? Function()? firstId,
    UsualMonth? usual,
    bool? loading,
    bool? saving,
    String? Function()? loadError,
    String? Function()? error,
  }) => DebtState(
    debts: debts ?? this.debts,
    updatedAt: updatedAt ?? this.updatedAt,
    fromCopy: fromCopy ?? this.fromCopy,
    openDebtId: openDebtId,
    payments: payments == null ? this.payments : payments(),
    extra: extra ?? this.extra,
    moveFinished: moveFinished ?? this.moveFinished,
    firstId: firstId == null ? this.firstId : firstId(),
    usual: usual ?? this.usual,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
  );
}

/// Sends [DataChanged] when a payment adds or removes a transaction, and
/// [BillsChanged] when a debt is saved or deleted together with its bill. Sends
/// [DebtPaidOff] when what the user just did ended a debt.
class DebtPresenter extends Presenter<DebtState> {
  /// The same period as Reports starts with, so the averages match.
  static const _usualMonths = 6;
  final DebtRepository _repository;
  final ReportRepository _reports;
  final DateTime Function() _now;
  final SavedCopy<Loaded<List<Debt>>>? _copy;
  String? _owner;

  /// Changes with the account; [_request] also changes with every load.
  int _generation = 0, _request = 0;
  String _newId = newUuid(), _newBillId = newUuid();

  /// Whether the next debts that load may show that one has just ended.
  bool _mayEnd = false;

  DebtPresenter(
    this._repository,
    this._reports, {
    DateTime Function()? now,
    this._copy,
  }) : _now = now ?? DateTime.now,
       super(DebtState());

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  /// The month that is [count] months from now.
  DateTime monthAfter(int count) {
    final now = _now();
    return DateTime(now.year, now.month + count);
  }

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _request++;
    _mayEnd = false;
    _renewIds();
    emit(DebtState());
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Until they are loaded, or instead when there is no connection.
  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null || state.debts != null || owner != _owner) return;
    emit(state.copyWith(debts: copy.value, updatedAt: copy.at, fromCopy: true));
  }

  /// Starts the planner with what the user pays now.
  Future<void> openPlanner() async {
    if (_owner == null || disposed) return;
    emit(state.copyWith(extra: 0, moveFinished: false, firstId: () => null));
    await refreshPlanner();
  }

  /// Loads the debts and what a usual month leaves.
  Future<void> refreshPlanner() => Future.wait([reload(), _loadUsual()]);

  /// Shows one debt and loads its payments.
  Future<void> openDebt(String id) async {
    if (_owner == null || disposed) return;
    emit(
      DebtState(
        debts: state.debts,
        updatedAt: state.updatedAt,
        fromCopy: state.fromCopy,
        openDebtId: id,
        extra: state.extra,
        moveFinished: state.moveFinished,
        firstId: state.firstId,
        usual: state.usual,
        saving: state.saving,
      ),
    );
    await reload();
  }

  /// Loads the debts, and the payments of the debt on show. Call it with
  /// [afterPayment] when the user has just paid something.
  Future<void> reload({bool afterPayment = false}) async {
    if (_owner == null || disposed) return;
    if (afterPayment) _mayEnd = true;
    final request = ++_request;
    final openId = state.openDebtId;
    emit(state.copyWith(loading: true, loadError: () => null));
    try {
      final debts = await _repository.loadDebts();
      if (request != _request) return;
      final open = debts.where((debt) => debt.id == openId).firstOrNull;
      final payments = open == null
          ? null
          : await _repository.loadPayments(open.id);
      if (request != _request) return;
      // A copy may be from before a debt ended, which is old news by now.
      final ended = _mayEnd && !state.fromCopy
          ? _justEnded(state.unpaid, debts)
          : const <Debt>[];
      _mayEnd = false;
      final now = _now();
      emit(
        state.copyWith(
          debts: debts,
          updatedAt: now,
          fromCopy: false,
          payments: () => payments,
          loading: false,
        ),
      );
      unawaited(_copy?.write(_owner!, Loaded(debts, now)));
      for (final debt in ended) {
        effect(DebtPaidOff(debt.id));
      }
    } catch (error) {
      if (request == _request) {
        emit(state.copyWith(loading: false, loadError: () => error.toString()));
      }
    }
  }

  /// The debts that were in [unpaid] and are now paid off. Cards are left out,
  /// because many people clear them every month and keep using them.
  static List<Debt> _justEnded(List<Debt> unpaid, List<Debt> debts) {
    final before = {for (final debt in unpaid) debt.id};
    return [
      for (final debt in debts)
        if (debt.paidOff &&
            debt.kind != DebtKind.card &&
            debt.startedOwed > 0 &&
            before.contains(debt.id))
          debt,
    ];
  }

  Future<void> _loadUsual() async {
    if (_owner == null || disposed) return;
    final generation = _generation;
    final months = [
      for (var ago = _usualMonths - 1; ago >= 0; ago--) monthAfter(-ago),
    ];
    UsualMonth usual;
    try {
      final totals = await _reports.load(months);
      final report = Report([
        for (final (i, month) in months.indexed) (month, totals[i]),
      ]);
      final income = report.averageIncome;
      usual = income == null || income == 0
          ? const UsualMonthUnknown()
          : UsualMonthLeaves(income - report.averageSpending!);
    } catch (_) {
      usual = const UsualMonthFailed();
    }
    if (generation == _generation) emit(state.copyWith(usual: usual));
  }

  void setExtra(int extra) {
    if (extra >= 0 && extra != state.extra) emit(state.copyWith(extra: extra));
  }

  void setMoveFinished(bool move) {
    if (move != state.moveFinished) emit(state.copyWith(moveFinished: move));
  }

  /// Chooses which debt gets the extra and the finished payments first.
  void setFirst(String id) {
    if (id != state.firstId) emit(state.copyWith(firstId: () => id));
  }

  void _renewIds() {
    _newId = newUuid();
    _newBillId = newUuid();
  }

  /// Call when an editor opens, so its retries share the new ids.
  void beginEditing() {
    if (state.saving) return;
    _renewIds();
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Adds a debt, or changes [debt] without changing what is owed. A [newBill]
  /// is added with it.
  Future<bool> save(DebtDraft draft, {Debt? debt, NewDebtBill? newBill}) {
    final clean = DebtDraft(
      name: draft.name.trim(),
      kind: draft.kind,
      owed: debt?.owed ?? draft.owed,
      rate: draft.kind.canHaveRate ? draft.rate : 0,
      monthlyPayment: draft.monthlyPayment,
      billId: draft.billId,
    );
    return _change(
      () => switch (newBill) {
        final bill? => _repository.saveWithBill(
          debt?.id ?? _newId,
          clean,
          bill,
          billId: _newBillId,
          today: debt == null ? today : null,
        ),
        null =>
          debt == null
              ? _repository.add(_newId, clean, today: today)
              : _repository.update(debt.id, clean),
      },
      invalid:
          DebtInputRules.draft(draft) ??
          (newBill == null
              ? null
              : draft.monthlyPayment == null
              ? 'Enter a monthly payment'
              : DebtInputRules.categoryId(newBill.categoryId)),
      done: newBill == null ? null : const BillsChanged(),
    );
  }

  /// Makes what is owed for [debt] match the user's statement.
  Future<bool> updateBalance(Debt debt, int owed) => _change(
    () => _repository.setOwed(debt.id, owed, today: today),
    invalid: amountError(owed, orZero: true),
    mayEnd: true,
  );

  /// Records an extra payment of [debt], outside its bill.
  Future<bool> pay(
    Debt debt, {
    required int amount,
    required DateTime paidOn,
    required String categoryId,
    String? moneyAccountId,
  }) => _change(
    () => _repository.pay(
      _newId,
      debt.id,
      amount: amount,
      paidOn: paidOn,
      categoryId: categoryId,
      moneyAccountId: moneyAccountId,
    ),
    invalid:
        (amount == 0
            ? 'Enter an amount above zero, like 500'
            : amountError(amount)) ??
        DebtInputRules.categoryId(categoryId) ??
        futureDateError(paidOn, today: today) ??
        DebtInputRules.extraPaidOn(debt, paidOn),
    done: const DataChanged(),
    mayEnd: true,
  );

  Future<bool> undoPayment(String id) =>
      _change(() => _repository.undoPayment(id), done: const DataChanged());

  Future<bool> delete(String id, {bool withBill = false}) => withBill
      ? _change(
          () => _repository.deleteWithBill(id),
          done: const BillsChanged(),
        )
      : _change(() => _repository.delete(id));

  Future<bool> _change(
    Future<void> Function() action, {
    String? invalid,
    PresentationEffect? done,
    bool mayEnd = false,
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
      _renewIds();
      emit(state.copyWith(saving: false));
      if (done != null) effect(done);
      unawaited(reload(afterPayment: mayEnd));
      return true;
    } catch (error) {
      if (generation == _generation) {
        emit(state.copyWith(saving: false, error: () => error.toString()));
      }
      return false;
    }
  }
}
