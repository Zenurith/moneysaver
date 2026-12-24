import 'dart:async';

import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/savings/model/savings_repository.dart';

/// Keeps goals in memory and, like the database, refuses overdrawing them.
class FakeSavingsRepository implements SavingsRepository {
  final goals = <String, SavingsGoalDraft>{};
  final entries = <String, SavingsEntryDraft>{};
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
  Future<void> updateGoal(String id, SavingsGoalDraft draft) =>
      _change('updateGoal $id', () => goals[id] = draft);
  @override
  Future<void> deleteGoal(String id) => _change('deleteGoal $id', () {
    goals.remove(id);
    entries.removeWhere((_, entry) => entry.goalId == id);
  });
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
