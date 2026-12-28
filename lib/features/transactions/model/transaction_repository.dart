import 'transaction.dart';

typedef TransactionPage = ({List<Transaction> items, bool hasMore});

abstract interface class TransactionRepository {
  /// Newest first.
  Future<TransactionPage> load(
    TransactionFilter filter, {
    required int offset,
    required int limit,
  });

  /// Saves a new transaction under [id]. Repeating it with the same id
  /// replaces the first attempt, so a retry never creates a duplicate.
  Future<void> add(String id, TransactionDraft draft);
  Future<void> update(String id, TransactionDraft draft);

  /// Keeps it for a while, so it can be restored.
  Future<void> delete(String id);
}

extension LoadAllTransactions on TransactionRepository {
  static const _pageSize = 500;

  /// Every matching transaction, page by page, until [stopped].
  Future<List<Transaction>> loadAll(
    TransactionFilter filter, {
    required bool Function() stopped,
  }) async {
    // By id, in case one added meanwhile shifts the pages.
    final all = <String, Transaction>{};
    for (var offset = 0; !stopped(); offset += _pageSize) {
      final page = await load(filter, offset: offset, limit: _pageSize);
      for (final transaction in page.items) {
        all[transaction.id] = transaction;
      }
      if (!page.hasMore) break;
    }
    return [...all.values];
  }
}
