import 'dart:async';
import 'dart:math';

import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/savings/model/savings_repository.dart';

/// Keeps goals in memory and, like the database, refuses overdrawing them.
class FakeSavingsRepository implements SavingsRepository {
  final goals = <String, SavingsGoalDraft>{};
  final entries = <String, SavingsEntryDraft>{};

  /// The wishlist item of each goal that has one.
  final wishIds = <String, String>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  void put(String id, {int target = 100000, int saved = 0, DateTime? date}) {
    goals[id] = SavingsGoalDraft(name: id, target: target, targetDate: date);
    if (saved > 0) {
      entries['$id entry'] = SavingsEntryDraft(
        goalId: id,
        type: SavingsType.deposit,
        amount: saved,
        date: DateTime(2026, 12),
      );
    }
  }

  int saved(String goalId) => entries.values
      .where((e) => e.goalId == goalId)
      .fold(
        0,
        (sum, e) =>
            sum + (e.type == SavingsType.deposit ? e.amount : -e.amount),
      );

  Future<T> _load<T>(T result) async {
    final error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<List<SavingsGoal>> loadGoals() => _load([
    for (final MapEntry(key: id, value: draft) in goals.entries)
      SavingsGoal(
        id: id,
        name: draft.name,
        target: draft.target,
        targetDate: draft.targetDate,
        saved: saved(id),
        wishId: wishIds[id],
      ),
  ]);

  @override
  Future<List<SavingsEntry>> loadEntries(String goalId) => _load([
    for (final MapEntry(key: id, value: draft) in entries.entries)
      if (draft.goalId == goalId)
        SavingsEntry(
          id: id,
          type: draft.type,
          amount: draft.amount,
          date: draft.date,
        ),
  ]);

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  /// Applies a change to the entries unless it overdraws [goalId].
  void _checked(String goalId, void Function() apply) {
    final before = Map.of(entries);
    apply();
    if (saved(goalId) < 0) {
      entries
        ..clear()
        ..addAll(before);
      throw const AppFailure('You cannot take out more than you have saved.');
    }
  }

  @override
  Future<void> addGoal(String id, SavingsGoalDraft draft) =>
      _change('addGoal', () => goals[id] = draft);
  @override
  Future<void> addGoalForWish(
    String wishId, {
    required String name,
    required int target,
  }) => _change('addGoalForWish $wishId', () {
    goals.putIfAbsent(
      wishId,
      () => SavingsGoalDraft(name: name, target: target),
    );
    wishIds[wishId] = wishId;
  });
  @override
  Future<Map<String, int>> savedForWishes({required DateTime before}) => _load({
    for (final MapEntry(key: goalId, value: wishId) in wishIds.entries)
      wishId: min(
        saved(goalId),
        entries.values
            .where((e) => e.goalId == goalId && e.date.isBefore(before))
            .fold(
              0,
              (sum, e) =>
                  sum + (e.type == SavingsType.deposit ? e.amount : -e.amount),
            ),
      ),
  });

  /// What the database does when a wishlist item is bought, skipped or deleted.
  void endWish(String wishId, {bool deleteGoal = false}) {
    final goalId = wishIds.entries
        .where((entry) => entry.value == wishId)
        .firstOrNull
        ?.key;
    if (goalId == null) return;
    wishIds.remove(goalId);
    if (deleteGoal) _remove(goalId);
  }

  void _remove(String id) {
    goals.remove(id);
    wishIds.remove(id);
    entries.removeWhere((_, entry) => entry.goalId == id);
  }

  @override
  Future<void> updateGoal(String id, SavingsGoalDraft draft) =>
      _change('updateGoal $id', () => goals[id] = draft);
  @override
  Future<void> deleteGoal(String id) =>
      _change('deleteGoal $id', () => _remove(id));
  @override
  Future<void> addEntry(String id, SavingsEntryDraft draft) => _change(
    'addEntry',
    () => _checked(draft.goalId, () => entries[id] = draft),
  );
  @override
  Future<void> deleteEntry(String id) => _change(
    'deleteEntry $id',
    () => _checked(entries[id]!.goalId, () => entries.remove(id)),
  );
}
