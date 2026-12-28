import '../../categories/model/category.dart';

/// A deleted transaction that can still be restored.
class DeletedTransaction {
  final String id, note;

  /// Positive minor units; the type of [category] says what it was.
  final int amount;
  final DateTime date;

  /// As it was when the transaction was deleted. It may be gone by now.
  final Category category;
  final int daysLeft;
  const DeletedTransaction({
    required this.id,
    required this.amount,
    required this.date,
    this.note = '',
    required this.category,
    required this.daysLeft,
  });
}

abstract interface class DeletedTransactionRepository {
  /// How long a deleted transaction is kept.
  static const days = 30;

  /// The most rows [load] returns.
  static const maxItems = 500;

  /// The latest first. Also erases those that are kept no longer.
  Future<List<DeletedTransaction>> load();

  /// Brings a transaction back with its links to bills, debts and so on, where
  /// those still exist. A retry is safe.
  Future<void> restore(String id);
  Future<void> erase(String id);
  Future<void> eraseAll();
}
