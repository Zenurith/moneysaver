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
  Future<void> updateGoal(String id, SavingsGoalDraft draft);

  /// Also deletes the goal's entries.
  Future<void> deleteGoal(String id);

  /// Fails when it would take out more than is saved.
  Future<void> addEntry(String id, SavingsEntryDraft draft);

  /// Fails when the money it added has already been taken out.
  Future<void> deleteEntry(String id);
}
