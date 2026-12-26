import 'dart:async';

import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/money_accounts/model/money_account_repository.dart';
import 'package:pratical/models/finance.dart';

import 'fake_transaction_repository.dart';

/// Keeps money accounts in memory, with balances from the fake transactions.
class FakeMoneyAccountRepository implements MoneyAccountRepository {
  final FakeTransactionRepository transactions;
  FakeMoneyAccountRepository(this.transactions);
  final accounts = <String, MoneyAccountDraft>{};
  final transfers = <String, MoneyTransfer>{};
  final corrections = <String, MoneyCorrection>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  void put(
    String id, {
    int opening = 10000,
    MoneyAccountKind kind = MoneyAccountKind.bank,
  }) =>
      accounts[id] = MoneyAccountDraft(name: id, kind: kind, opening: opening);

  int _balance(String id) {
    var balance = accounts[id]!.opening;
    for (final t in transactions.stored.values) {
      if (t.moneyAccountId != id) continue;
      balance += t.type == EntryType.income ? t.amount : -t.amount;
    }
    for (final t in transfers.values) {
      if (t.toId == id) balance += t.amount;
      if (t.fromId == id) balance -= t.amount;
    }
    for (final c in corrections.values) {
      if (c.accountId == id) balance += c.amount;
    }
    return balance;
  }

  Future<T> _load<T>(T result) async {
    final error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<List<MoneyAccount>> loadAccounts() => _load([
    for (final MapEntry(key: id, value: draft) in accounts.entries)
      MoneyAccount(
        id: id,
        name: draft.name,
        kind: draft.kind,
        opening: draft.opening,
        balance: _balance(id),
      ),
  ]);

  @override
  Future<List<MoneyTransfer>> loadTransfers() =>
      _load([...transfers.values.toList().reversed]);

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  @override
  Future<void> addAccount(String id, MoneyAccountDraft draft) =>
      _change('add', () => accounts[id] = draft);
  @override
  Future<void> updateAccount(String id, MoneyAccountDraft draft) =>
      _change('update $id', () => accounts[id] = draft);

  @override
  Future<void> deleteAccount(String id) => _change('delete $id', () {
    accounts.remove(id);
    corrections.removeWhere((_, c) => c.accountId == id);
    for (final t in [...transactions.stored.values]) {
      if (t.moneyAccountId != id) continue;
      transactions.put(
        testTransaction(
          t.id,
          type: t.type,
          categoryId: t.categoryId,
          amount: t.amount,
          date: t.date,
          note: t.note,
        ),
      );
    }
    transfers.updateAll(
      (_, t) => MoneyTransfer(
        id: t.id,
        fromId: t.fromId == id ? null : t.fromId,
        toId: t.toId == id ? null : t.toId,
        amount: t.amount,
        date: t.date,
      ),
    );
    transfers.removeWhere((_, t) => t.fromId == null && t.toId == null);
  });

  @override
  Future<void> addTransfer(String id, MoneyTransferDraft draft) => _change(
    'transfer',
    () => transfers[id] = MoneyTransfer(
      id: id,
      fromId: draft.fromId,
      toId: draft.toId,
      amount: draft.amount,
      date: draft.date,
    ),
  );
  @override
  Future<void> deleteTransfer(String id) =>
      _change('deleteTransfer $id', () => transfers.remove(id));

  @override
  Future<List<MoneyCorrection>> loadCorrections() =>
      _load([...corrections.values.toList().reversed]);
  @override
  Future<void> correct(
    String id,
    String accountId, {
    required int balance,
    required DateTime date,
  }) => _change('correct $accountId', () {
    corrections.remove(id);
    final difference = balance - _balance(accountId);
    if (difference == 0) return;
    corrections[id] = MoneyCorrection(
      id: id,
      accountId: accountId,
      amount: difference,
      date: date,
    );
  });
  @override
  Future<void> deleteCorrection(String id) =>
      _change('deleteCorrection $id', () => corrections.remove(id));
}
