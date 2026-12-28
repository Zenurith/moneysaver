import 'dart:async';

import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/debts/model/debt_repository.dart';

import 'fake_bill_repository.dart';

/// Keeps debts in memory. Like the database, payments of the bill made after
/// the amount was set lower what is owed.
class FakeDebtRepository implements DebtRepository {
  final FakeBillRepository bills;
  FakeDebtRepository(this.bills);
  final debts = <String, DebtDraft>{};

  /// Estimated interest by debt, which the database works out.
  final interest = <String, int>{};
  final _counted = <String, Set<String>>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate;
  int loads = 0;

  void put(
    String id, {
    int owed = 100000,
    int rate = 0,
    int? payment = 10000,
    DebtKind? kind,
    String? billId,
  }) => _save(
    id,
    DebtDraft(
      name: id,
      kind: kind ?? (rate > 0 ? DebtKind.card : DebtKind.instalments),
      owed: owed,
      rate: rate,
      monthlyPayment: payment,
      billId: billId,
    ),
  );

  void _save(String id, DebtDraft draft) {
    debts[id] = draft;
    interest.remove(id);
    _counted[id] = {...bills.payments.keys};
  }

  Iterable<String> _payments(String id, DebtDraft debt) sync* {
    for (final MapEntry(key: payment, value: (:billId, dueDate: _))
        in bills.payments.entries) {
      if (billId != debt.billId || _counted[id]!.contains(payment)) continue;
      if (bills.transactions.stored.containsKey(payment)) yield payment;
    }
  }

  int _owed(String id, DebtDraft debt) {
    final paid = _payments(id, debt).fold(
      0,
      (sum, payment) => sum + bills.transactions.stored[payment]!.amount,
    );
    final before = debt.owed + (interest[id] ?? 0);
    return paid > before ? 0 : before - paid;
  }

  @override
  Future<List<DebtPayment>> loadPayments(Debt debt) async => [
    for (final payment in _payments(debt.id, debts[debt.id]!).toList().reversed)
      DebtPayment(
        amount: bills.transactions.stored[payment]!.amount,
        paidOn: bills.transactions.stored[payment]!.date,
      ),
  ];

  @override
  Future<List<Debt>> loadDebts() async {
    loads++;
    final error = loadError;
    final result = [
      for (final MapEntry(key: id, value: debt) in debts.entries)
        Debt(
          id: id,
          name: debt.name,
          kind: debt.kind,
          enteredOwed: debt.owed,
          enteredAt: DateTime(2026, 12, 24),
          owed: _owed(id, debt),
          interest: interest[id] ?? 0,
          rate: debt.rate,
          monthlyPayment: debt.monthlyPayment,
          // The database unlinks a deleted bill.
          billId: bills.bills.containsKey(debt.billId) ? debt.billId : null,
        ),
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

  @override
  Future<void> add(String id, DebtDraft draft) =>
      _change('add', () => _save(id, draft));

  @override
  Future<void> update(String id, DebtDraft draft, {required bool setOwed}) =>
      _change(setOwed ? 'update and set' : 'update', () {
        if (setOwed) return _save(id, draft);
        debts[id] = DebtDraft(
          name: draft.name,
          kind: draft.kind,
          owed: debts[id]!.owed,
          rate: draft.rate,
          monthlyPayment: draft.monthlyPayment,
          billId: draft.billId,
        );
      });

  @override
  Future<void> delete(String id) => _change('delete', () => debts.remove(id));
}
