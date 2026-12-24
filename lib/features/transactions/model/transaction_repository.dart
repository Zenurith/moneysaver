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
  Future<void> delete(String id);
}
