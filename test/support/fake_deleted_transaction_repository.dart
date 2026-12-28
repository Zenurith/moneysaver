import 'dart:async';

import 'package:pratical/features/transactions/model/deleted_transaction.dart';

import 'fake_category_repository.dart';
import 'fake_transaction_repository.dart';

/// Restores what was deleted from the fake transactions.
class FakeDeletedTransactionRepository implements DeletedTransactionRepository {
  final FakeTransactionRepository transactions;
  FakeDeletedTransactionRepository(this.transactions);
  Object? loadError, changeError;
  Completer<void>? loadGate, changeGate;
  int loads = 0;

  @override
  Future<List<DeletedTransaction>> load() async {
    loads++;
    final items = [
      for (final t in transactions.deleted.values.toList().reversed)
        DeletedTransaction(
          id: t.id,
          amount: t.amount,
          date: t.date,
          note: t.note,
          category: testCategory(t.categoryId, t.categoryId, type: t.type),
          daysLeft: 30,
        ),
    ];
    await loadGate?.future;
    if (loadError != null) throw loadError!;
    return items;
  }

  Future<void> _change(void Function() apply) async {
    await changeGate?.future;
    if (changeError != null) throw changeError!;
    apply();
  }

  @override
  Future<void> restore(String id) => _change(() {
    final transaction = transactions.deleted.remove(id);
    if (transaction != null) transactions.put(transaction);
  });
  @override
  Future<void> erase(String id) =>
      _change(() => transactions.deleted.remove(id));
  @override
  Future<void> eraseAll() => _change(transactions.deleted.clear);
}
