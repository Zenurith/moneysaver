import 'wish.dart';

abstract interface class WishlistRepository {
  /// Every item, the oldest first.
  Future<List<Wish>> load();

  /// Saves a new item under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe.
  Future<void> add(String id, WishDraft draft, {required DateTime addedOn});

  /// Fails when the item was already bought or skipped.
  Future<void> update(String id, WishDraft draft);

  /// Keeps the transaction of a bought item, and its savings goal.
  Future<void> delete(String id);

  /// Marks the item as not bought. Its savings goal is deleted with
  /// [deleteGoal], and an ordinary goal from then on without. Safe to repeat.
  Future<void> skip(String id, {required bool deleteGoal});

  /// Keeps the answer to "Was it worth it?". Fails unless the item is bought.
  Future<void> review(String id, WishWorth worth);

  /// Marks the item as bought and adds a transaction. Repeating it with the
  /// same [transactionId] never adds a second one. Fails when the item was
  /// already bought or skipped. [deleteGoal] works as in [skip].
  Future<void> buy(
    String transactionId,
    String id, {
    required String categoryId,
    required int amount,
    required DateTime boughtOn,
    String? moneyAccountId,
    required bool deleteGoal,
  });
}
