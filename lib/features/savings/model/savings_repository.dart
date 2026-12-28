import 'savings_goal.dart';

abstract interface class SavingsRepository {
  /// The most entries [loadEntries] returns.
  static const maxEntries = 100;

  /// Every goal, oldest first.
  Future<List<SavingsGoal>> loadGoals();

  /// The goal's latest entries, newest first.
  Future<List<SavingsEntry>> loadEntries(String goalId);

  /// Saves a new goal under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe. The same goes for [addEntry].
  Future<void> addGoal(String id, SavingsGoalDraft draft);

  /// Starts a goal for a wishlist item, under the item's own id. Repeating it
  /// changes nothing. Fails when the item was already bought or skipped.
  Future<void> addGoalForWish(
    String wishId, {
    required String name,
    required int target,
  });

  /// What was saved for each wishlist item before [day] and is still there, by
  /// the id of the item.
  Future<Map<String, int>> savedForWishes({required DateTime before});
  Future<void> updateGoal(String id, SavingsGoalDraft draft);

  /// Also deletes the goal's entries.
  Future<void> deleteGoal(String id);

  /// Fails when it would take out more than is saved.
  Future<void> addEntry(String id, SavingsEntryDraft draft);

  /// Fails when the money it added has already been taken out.
  Future<void> deleteEntry(String id);
}
