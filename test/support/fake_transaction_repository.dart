import 'dart:async';

import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/transaction_repository.dart';
import 'package:pratical/models/finance.dart';

Transaction testTransaction(
  String id, {
  EntryType type = EntryType.expense,
  String categoryId = 'food',
  int amount = 1550,
  DateTime? date,
  String note = '',
  String? moneyAccountId,
}) => Transaction(
  id: id,
  type: type,
  categoryId: categoryId,
  amount: amount,
  date: date ?? DateTime(2026, 12, 24),
  note: note,
  moneyAccountId: moneyAccountId,
);

/// Keeps transactions in memory and filters them like the database does.
class FakeTransactionRepository implements TransactionRepository {
  final stored = <String, Transaction>{};

  /// Those that can be restored, the latest last.
  final deleted = <String, Transaction>{};
  final loads = <({TransactionFilter filter, int offset, int limit})>[];
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  void put(Transaction transaction) => stored[transaction.id] = transaction;

  @override
  Future<TransactionPage> load(
    TransactionFilter filter, {
    required int offset,
    required int limit,
  }) async {
    loads.add((filter: filter, offset: offset, limit: limit));
    final month = filter.month;
    final matches = [
      for (final t in stored.values)
        if ((month == null || periodOf(t.date) == periodOf(month)) &&
            (filter.type == null || t.type == filter.type) &&
            (filter.categoryId == null || t.categoryId == filter.categoryId) &&
            (filter.moneyAccountId == null ||
                t.moneyAccountId == filter.moneyAccountId) &&
            t.note.toLowerCase().contains(filter.query.toLowerCase()))
          t,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return (
      items: matches.skip(offset).take(limit).toList(),
      hasMore: matches.length > offset + limit,
    );
  }

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  void _store(String id, TransactionDraft draft) => put(
    Transaction(
      id: id,
      type: draft.type,
      categoryId: draft.categoryId,
      amount: draft.amount,
      date: draft.date,
      note: draft.note,
      moneyAccountId: draft.moneyAccountId,
    ),
  );

  @override
  Future<void> add(String id, TransactionDraft draft) =>
      _change('add', () => _store(id, draft));
  @override
  Future<void> update(String id, TransactionDraft draft) =>
      _change('update $id', () => _store(id, draft));
  @override
  Future<void> delete(String id) => _change('delete $id', () {
    final transaction = stored.remove(id);
    if (transaction != null) deleted[id] = transaction;
  });
}
