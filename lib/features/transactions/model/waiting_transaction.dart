import '../../../models/finance.dart';
import 'transaction.dart';

/// A new transaction that is only on this device, until it can be sent.
class WaitingTransaction {
  /// Also its id once it is sent, so sending it twice never adds it twice.
  final String id;
  final TransactionDraft draft;

  /// Why the server refused it, or null.
  final String? problem;

  /// Deleted before it was sent. It may still have arrived, when only the reply
  /// was lost, so the server is asked to delete it too.
  final bool deleted;
  const WaitingTransaction(
    this.id,
    this.draft, {
    this.problem,
    this.deleted = false,
  });

  /// What the waiting transactions add up to, in minor units.
  static ({int spent, int received}) totals(List<WaitingTransaction> items) {
    var spent = 0, received = 0;
    for (final WaitingTransaction(:draft) in items) {
      draft.type == EntryType.expense
          ? spent += draft.amount
          : received += draft.amount;
    }
    return (spent: spent, received: received);
  }
}

/// Keeps them on this device, per user, so they outlast the app and a session
/// that ends by itself.
abstract interface class WaitingTransactionRepository {
  /// Oldest first.
  Future<List<WaitingTransaction>> load(String owner);

  /// Replaces all of them.
  Future<void> save(String owner, List<WaitingTransaction> items);
}

/// Where a new transaction goes when it cannot be sent.
abstract interface class TransactionKeeper {
  /// Whether the server could not be reached the last time.
  bool get offline;

  /// Whether the transaction with [id] is waiting here.
  bool keeps(String id);

  /// Whether spending of [amount] on [date] is waiting here.
  bool keepsSpending(int amount, DateTime date);

  /// Adds or replaces it. [failed] says that sending it was just tried.
  Future<void> keep(String id, TransactionDraft draft, {bool failed = false});
  Future<void> discard(String id);
}
