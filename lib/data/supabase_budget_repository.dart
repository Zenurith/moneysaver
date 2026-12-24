import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/budgets/model/budget.dart';
import '../features/budgets/model/budget_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';
import 'supabase_monthly_totals.dart';

class SupabaseBudgetRepository implements BudgetRepository {
  static const _messages = {
    '23505': 'You already have a budget for this.',
    '23503': 'This category is no longer available. Choose another one.',
    'PGRST116': 'This budget no longer exists.',
  };
  final SupabaseClient _client;
  const SupabaseBudgetRepository(this._client);

  SupabaseQueryBuilder get _table => _client.from('budgets');

  @override
  Future<List<BudgetProgress>> load(DateTime month) async {
    final (budgets, totals) = await waitBoth(
      guardSupabase(
        () async =>
            (await _table
                    .select('id, category_id, limit_amount, alert_threshold')
                    .eq('period', periodOf(month)))
                .map(_budget)
                .toList(),
      ),
      loadMonthlyTotals(_client, month),
    );
    return budgetProgress(budgets, totals);
  }

  @override
  Future<void> add(String id, BudgetDraft draft) => guardSupabase(
    () async => await _table.upsert({
      'id': id,
      'period': periodOf(draft.month),
      'category_id': draft.categoryId,
      ..._limits(draft),
    }),
    messages: _messages,
  );

  @override
  Future<void> update(String id, BudgetDraft draft) => guardSupabase(
    // Selecting the row makes an update that matches nothing fail.
    () async =>
        await _table.update(_limits(draft)).eq('id', id).select('id').single(),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) =>
      guardSupabase(() async => await _table.delete().eq('id', id));

  @override
  Future<int> copy({required DateTime from, required DateTime to}) =>
      guardSupabase(() async {
        final rows = await _table
            .select('category_id, limit_amount, alert_threshold')
            .eq('period', periodOf(from));
        if (rows.isNotEmpty) {
          await _table.upsert(
            [
              for (final row in rows) {...row, 'period': periodOf(to)},
            ],
            onConflict: 'user_id,period,category_id',
            ignoreDuplicates: true,
          );
        }
        return rows.length;
      }, messages: _messages);

  static Map<String, int> _limits(BudgetDraft draft) => {
    'limit_amount': draft.limit,
    'alert_threshold': draft.alertThreshold,
  };

  static Budget _budget(Map<String, dynamic> row) => Budget(
    id: row['id'] as String,
    categoryId: row['category_id'] as String?,
    limit: row['limit_amount'] as int,
    alertThreshold: row['alert_threshold'] as int,
  );
}
