import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/savings/model/savings_goal.dart';
import '../features/savings/model/savings_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseSavingsRepository implements SavingsRepository {
  static const _goalMessages = {'PGRST116': 'This goal no longer exists.'};
  final SupabaseClient _client;
  const SupabaseSavingsRepository(this._client);

  SupabaseQueryBuilder get _goals => _client.from('savings_goals');
  SupabaseQueryBuilder get _entries => _client.from('savings_entries');

  @override
  Future<List<SavingsGoal>> loadGoals() => guardSupabase(
    () async =>
        (await _goals
                .select(
                  'id, name, target_amount, target_date, saved_amount, '
                  'wishlist_item_id',
                )
                .order('created_at', ascending: true))
            .map(_goal)
            .toList(),
  );

  @override
  Future<List<SavingsEntry>> loadEntries(String goalId) => guardSupabase(
    () async =>
        (await _entries
                .select('id, type, amount, date')
                .eq('goal_id', goalId)
                .order('date', ascending: false)
                .order('created_at', ascending: false)
                .limit(SavingsRepository.maxEntries))
            .map(_entry)
            .toList(),
  );

  @override
  Future<void> addGoal(String id, SavingsGoalDraft draft) => guardSupabase(
    () async => await _goals.upsert({'id': id, ..._row(draft)}),
  );

  @override
  Future<void> addGoalForWish(
    String wishId, {
    required String name,
    required int target,
  }) => guardSupabase(
    () async => await _goals.upsert({
      'id': wishId,
      'name': name,
      'target_amount': target,
      'wishlist_item_id': wishId,
    }, ignoreDuplicates: true),
    messages: const {
      // Raised by a database trigger.
      'MS003': 'This item was already bought, skipped or deleted.',
    },
  );

  @override
  Future<Map<String, int>> savedForWishes({required DateTime before}) =>
      guardSupabase(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'wish_savings_before',
          params: {'p_day': dateOf(before)},
        );
        return {
          for (final row in rows.cast<Map<String, dynamic>>())
            row['wishlist_item_id'] as String: row['saved'] as int,
        };
      });

  @override
  Future<void> updateGoal(String id, SavingsGoalDraft draft) => guardSupabase(
    // Selecting the row makes an update that matches nothing fail.
    () async =>
        await _goals.update(_row(draft)).eq('id', id).select('id').single(),
    messages: _goalMessages,
  );

  @override
  Future<void> deleteGoal(String id) =>
      guardSupabase(() async => await _goals.delete().eq('id', id));

  @override
  Future<void> addEntry(String id, SavingsEntryDraft draft) => guardSupabase(
    () async => await _entries.upsert({
      'id': id,
      'goal_id': draft.goalId,
      'type': draft.type.name,
      'amount': draft.amount,
      'date': dateOf(draft.date),
    }),
    messages: const {
      '23514': 'You cannot take out more than you have saved.',
      '23503': 'This goal no longer exists.',
    },
  );

  @override
  Future<void> deleteEntry(String id) => guardSupabase(
    () async => await _entries.delete().eq('id', id),
    messages: const {
      '23514':
          'Some of this money has been taken out, so it cannot be removed.',
    },
  );

  static Map<String, Object?> _row(SavingsGoalDraft draft) => {
    'name': draft.name,
    'target_amount': draft.target,
    'target_date': switch (draft.targetDate) {
      final date? => dateOf(date),
      null => null,
    },
  };

  static SavingsGoal _goal(Map<String, dynamic> row) => SavingsGoal(
    id: row['id'] as String,
    name: row['name'] as String,
    target: row['target_amount'] as int,
    saved: row['saved_amount'] as int,
    targetDate: switch (row['target_date']) {
      final String date => DateTime.parse(date),
      _ => null,
    },
    wishId: row['wishlist_item_id'] as String?,
  );

  static SavingsEntry _entry(Map<String, dynamic> row) => SavingsEntry(
    id: row['id'] as String,
    type: SavingsType.values.byName(row['type'] as String),
    amount: row['amount'] as int,
    date: DateTime.parse(row['date'] as String),
  );
}
