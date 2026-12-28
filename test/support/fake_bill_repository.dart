import 'dart:async';

import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/bills/model/bill_repository.dart';

import 'fake_transaction_repository.dart';

/// Keeps bills in memory. Paying adds to the fake transactions, and moves the
/// due date by one simple step; the database tests cover month ends.
class FakeBillRepository implements BillRepository {
  final FakeTransactionRepository transactions;
  FakeBillRepository(this.transactions);
  final bills = <String, Bill>{};
  final payments = <String, ({String billId, DateTime dueDate})>{};
  final changes = <String>[];
  BillDraft? draft;
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  void put(
    String id, {
    int amount = 5000,
    BillRepeat repeat = BillRepeat.monthly,
    DateTime? due,
    String categoryId = 'bills',
    String? name,
  }) => _store(
    id,
    name ?? id,
    categoryId,
    amount,
    repeat,
    due ?? DateTime(2026, 12, 28),
  );

  void _store(
    String id,
    String name,
    String categoryId,
    int amount,
    BillRepeat repeat,
    DateTime? due,
  ) => bills[id] = Bill(
    id: id,
    name: name,
    categoryId: categoryId,
    amount: amount,
    repeat: repeat,
    dueDate: due,
    addedAt: bills[id]?.addedAt ?? DateTime(2026, 1, 1, 0, 0, bills.length),
  );

  void _move(String id, DateTime? due) {
    final bill = bills[id]!;
    _store(id, bill.name, bill.categoryId, bill.amount, bill.repeat, due);
  }

  Future<T> _load<T>(T result) async {
    final error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<List<Bill>> loadBills() {
    final last = DateTime(9999);
    return _load(
      [...bills.values]
        ..sort((a, b) => (a.dueDate ?? last).compareTo(b.dueDate ?? last)),
    );
  }

  @override
  Future<List<BillPayment>> loadPayments(String billId) => _load([
    for (final MapEntry(key: id, value: payment)
        in payments.entries.toList().reversed)
      if (payment.billId == billId)
        BillPayment(
          id: id,
          dueDate: payment.dueDate,
          amount: transactions.stored[id]?.amount,
          paidOn: transactions.stored[id]?.date,
        ),
  ]);

  @override
  Future<int> loadPaidTotal({
    required DateTime from,
    required DateTime before,
  }) => _load(
    payments.keys
        .map((id) => transactions.stored[id])
        .nonNulls
        .where((t) => !t.date.isBefore(from) && t.date.isBefore(before))
        .fold(0, (sum, t) => sum + t.amount),
  );

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  void _save(String id, BillDraft draft) {
    this.draft = draft;
    _store(
      id,
      draft.name,
      draft.categoryId,
      draft.amount,
      draft.repeat,
      draft.dueDate ?? bills[id]?.dueDate,
    );
  }

  @override
  Future<void> add(String id, BillDraft draft) =>
      _change('add', () => _save(id, draft));
  @override
  Future<void> update(String id, BillDraft draft) =>
      _change('update $id', () => _save(id, draft));
  @override
  Future<void> end(String id) => _change('end $id', () => _move(id, null));
  @override
  Future<void> delete(String id) => _change('delete $id', () {
    bills.remove(id);
    payments.removeWhere((_, payment) => payment.billId == id);
  });

  @override
  Future<void> pay(
    String paymentId,
    Bill bill, {
    required int amount,
    required DateTime paidOn,
    String? moneyAccountId,
  }) => _change('pay ${bill.id}', () {
    final repeated = payments.containsKey(paymentId);
    final due = bill.dueDate!;
    if (!repeated && bills[bill.id]?.dueDate != due) {
      throw const AppFailure('This bill was already paid');
    }
    transactions.put(
      testTransaction(
        paymentId,
        categoryId: bill.categoryId,
        amount: amount,
        date: paidOn,
        note: bill.name,
        moneyAccountId: moneyAccountId,
      ),
    );
    if (repeated) return;
    payments[paymentId] = (billId: bill.id, dueDate: due);
    _move(bill.id, switch (bill.repeat) {
      BillRepeat.none => null,
      BillRepeat.weekly => DateTime(due.year, due.month, due.day + 7),
      BillRepeat.monthly => DateTime(due.year, due.month + 1, due.day),
      BillRepeat.yearly => DateTime(due.year + 1, due.month, due.day),
    });
  });

  @override
  Future<void> undoPayment(String paymentId) => _change('undo', () {
    final payment = payments.remove(paymentId)!;
    transactions.stored.remove(paymentId);
    _move(payment.billId, payment.dueDate);
  });
}
