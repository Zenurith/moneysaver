import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/categories/model/category.dart';
import '../features/transactions/model/deleted_transaction.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseDeletedTransactionRepository
    implements DeletedTransactionRepository {
  final SupabaseClient _client;
  const SupabaseDeletedTransactionRepository(this._client);

  SupabaseQueryBuilder get _table => _client.from('deleted_transactions');

  @override
  Future<List<DeletedTransaction>> load() => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'recently_deleted_transactions',
    );
    return rows.cast<Map<String, dynamic>>().map(_deleted).toList();
  });

  @override
  Future<void> restore(String id) => guardSupabase(
    () async => await _client.rpc<void>(
      'restore_transaction',
      params: {'p_transaction_id': id},
    ),
    messages: const {
      // Raised by the database function.
      'MS009': 'This transaction can no longer be restored.',
    },
  );

  @override
  Future<void> erase(String id) =>
      guardSupabase(() async => await _table.delete().eq('id', id));

  @override
  Future<void> eraseAll() => guardSupabase(
    // Supabase wants a filter for every delete. The access rules limit this to
    // the user's own rows.
    () async => await _table.delete().not('id', 'is', null),
  );

  static DeletedTransaction _deleted(Map<String, dynamic> row) =>
      DeletedTransaction(
        id: row['id'] as String,
        amount: row['amount'] as int,
        date: DateTime.parse(row['date'] as String),
        note: row['note'] as String,
        category: Category(
          id: row['category_id'] as String,
          name: row['category_name'] as String,
          type: EntryType.values.byName(row['type'] as String),
          icon: row['category_icon'] as String,
          color: row['category_color'] as String,
        ),
        daysLeft: row['days_left'] as int,
      );
}
