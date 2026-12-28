import 'dart:async';

import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/debts/model/debt_repository.dart';

import 'fake_bill_repository.dart';
import 'fake_transaction_repository.dart';

typedef _Payment = ({String debtId, bool fromBill, DateTime recordedAt});

/// Keeps debts in memory. Like the database, payments recorded after the amount
/// was entered, and not made before that day, lower what is owed. A payment and
/// its transaction share one id.
class FakeDebtRepository implements DebtRepository {
  final FakeBillRepository bills;
  FakeDebtRepository(this.bills);
  final debts = <String, DebtDraft>{};

  /// Estimated interest by debt, which the database works out.
  final interest = <String, int>{};
  final payments = <String, _Payment>{};
  final _entered = <String, ({DateTime at, DateTime on})>{};
  final _seen = <String>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate;
  int loads = 0;

  var _clock = DateTime(2026, 12, 24);
  DateTime _tick() => _clock = _clock.add(const Duration(seconds: 1));

  void put(
    String id, {
    int owed = 100000,
    int rate = 0,
    int? payment = 10000,
    DebtKind? kind,
    String? billId,
    DateTime? enteredOn,
  }) {
    _recordBillPayments();
    debts[id] = DebtDraft(
      name: id,
      kind: kind ?? (rate > 0 ? DebtKind.card : DebtKind.instalments),
      owed: owed,
      rate: rate,
      monthlyPayment: payment,
      billId: billId,
    );
    _enter(id, enteredOn ?? DateTime(2026, 12, 24));
  }

  void _enter(String id, DateTime today) {
    interest.remove(id);
    _entered[id] = (at: _tick(), on: today);
  }

  /// Like the trigger on bill payments.
  void _recordBillPayments() {
    for (final MapEntry(key: id, value: paid) in bills.payments.entries) {
      if (!_seen.add(id)) continue;
      for (final MapEntry(key: debtId, value: debt) in debts.entries) {
        if (debt.billId != paid.billId) continue;
        payments[id] = (debtId: debtId, fromBill: true, recordedAt: _tick());
      }
    }
  }

  List<DebtPayment> _payments(String debtId) {
    _recordBillPayments();
    final stored = bills.transactions.stored;
    return [
      for (final MapEntry(key: id, value: payment)
          in payments.entries.toList().reversed)
        if (payment.debtId == debtId)
          if (stored[id] case final transaction?)
            DebtPayment(
              id: id,
              categoryId: transaction.categoryId,
              amount: transaction.amount,
              paidOn: transaction.date,
              recordedAt: payment.recordedAt,
              fromBill: payment.fromBill,
              billId: bills.payments[id]?.billId,
            ),
    ];
  }

  Debt _debt(String id, DebtDraft debt) {
    Debt withOwed(int owed) => Debt(
      id: id,
      name: debt.name,
      kind: debt.kind,
      enteredOwed: debt.owed,
      enteredAt: _entered[id]!.at,
      enteredOn: _entered[id]!.on,
      owed: owed < 0 ? 0 : owed,
      interest: interest[id] ?? 0,
      rate: debt.rate,
      monthlyPayment: debt.monthlyPayment,
      // The database unlinks a deleted bill.
      billId: bills.bills.containsKey(debt.billId) ? debt.billId : null,
    );
    final before = withOwed(debt.owed + (interest[id] ?? 0));
    return withOwed(
      _payments(id)
          .where(before.counts)
          .fold(before.owed, (owed, p) => owed - p.amount),
    );
  }

  @override
  Future<List<DebtPayment>> loadPayments(String id) async => _payments(id);

  @override
  Future<List<Debt>> loadDebts() async {
    loads++;
    final error = loadError;
    final result = [
      for (final MapEntry(key: id, value: debt) in debts.entries)
        _debt(id, debt),
    ];
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  static DebtDraft _withOwed(DebtDraft draft, int owed) => DebtDraft(
    name: draft.name,
    kind: draft.kind,
    owed: owed,
    rate: draft.rate,
    monthlyPayment: draft.monthlyPayment,
    billId: draft.billId,
  );

  @override
  Future<void> add(String id, DebtDraft draft, {required DateTime today}) =>
      _change('add', () {
        debts[id] = draft;
        _enter(id, today);
      });

  @override
  Future<void> update(String id, DebtDraft draft) => _change('update', () {
    _recordBillPayments();
    debts[id] = _withOwed(draft, debts[id]!.owed);
  });

  @override
  Future<void> setOwed(String id, int owed, {required DateTime today}) =>
      _change('set owed', () {
        _recordBillPayments();
        debts[id] = _withOwed(debts[id]!, owed);
        _enter(id, today);
      });

  @override
  Future<void> delete(String id) => _change('delete', () => debts.remove(id));

  @override
  Future<void> pay(
    String paymentId,
    String id, {
    required int amount,
    required DateTime paidOn,
    required String categoryId,
    String? moneyAccountId,
  }) => _change('pay', () {
    bills.transactions.put(
      testTransaction(
        paymentId,
        categoryId: categoryId,
        amount: amount,
        date: paidOn,
        note: debts[id]!.name,
        moneyAccountId: moneyAccountId,
      ),
    );
    payments[paymentId] ??= (debtId: id, fromBill: false, recordedAt: _tick());
  });

  @override
  Future<void> undoPayment(String paymentId) async {
    final paid = bills.payments[paymentId];
    if (paid == null) {
      return _change('undo', () {
        payments.remove(paymentId);
        bills.transactions.stored.remove(paymentId);
      });
    }
    final latest = bills.payments.entries
        .lastWhere((entry) => entry.value.billId == paid.billId)
        .key;
    if (latest != paymentId) throw const AppFailure('Not the latest payment');
    await bills.undoPayment(paymentId);
    payments.remove(paymentId);
  }
}
