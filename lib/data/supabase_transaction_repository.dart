import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/transactions/model/transaction.dart';
import '../features/transactions/model/transaction_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseTransactionRepository implements TransactionRepository {
  static const _messages = {
    '23503':
        'This category or account is no longer available. '
        'Choose another one.',
    'PGRST116': 'This transaction no longer exists.',
    'MS010':
        'This is the payment of a bill or debt, so it must stay an expense. '
        'If it is wrong, undo the payment in Bills or Debts.',
  };
  final SupabaseClient _client;
  const SupabaseTransactionRepository(this._client);

  SupabaseQueryBuilder get _table => _client.from('transactions');

  @override
  Future<TransactionPage> load(
    TransactionFilter filter, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    var query = _table.select(
      'id, type, category_id, amount, date, note, money_account_id',
    );
    if (filter.month case final month?) {
      query = query
          .gte('date', dateOf(DateTime(month.year, month.month)))
          .lt('date', dateOf(DateTime(month.year, month.month + 1)));
    }
    if (filter.type case final type?) query = query.eq('type', type.name);
    if (filter.categoryId case final id?) query = query.eq('category_id', id);
    if (filter.moneyAccountId case final id?) {
      query = query.eq('money_account_id', id);
    }
    if (filter.query.isNotEmpty) {
      // Treat % and _ as ordinary characters, not wildcards.
      final text = filter.query.replaceAllMapped(
        RegExp(r'[\\%_]'),
        (match) => '\\${match[0]}',
      );
      query = query.ilike('note', '%$text%');
    }
    // One extra row tells us whether there is another page.
    final rows = await query
        .order('date')
        .order('created_at')
        .order('id')
        .range(offset, offset + limit);
    return (
      items: rows.take(limit).map(_transaction).toList(),
      hasMore: rows.length > limit,
    );
  });

  @override
  Future<void> add(String id, TransactionDraft draft) => guardSupabase(
    () async => await _table.upsert({'id': id, ..._values(draft)}),
    messages: _messages,
  );

  @override
  Future<void> update(String id, TransactionDraft draft) => guardSupabase(
    // Selecting the row makes an update that matches nothing fail.
    () async =>
        await _table.update(_values(draft)).eq('id', id).select('id').single(),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) => guardSupabase(
    // Deleting the row itself would leave nothing to restore.
    () async => await _client.rpc<void>(
      'delete_transaction',
      params: {'p_transaction_id': id},
    ),
  );

  static Map<String, Object?> _values(TransactionDraft draft) => {
    'type': draft.type.name,
    'category_id': draft.categoryId,
    'amount': draft.amount,
    'date': dateOf(draft.date),
    'note': draft.note,
    'money_account_id': draft.moneyAccountId,
  };

  static Transaction _transaction(Map<String, dynamic> row) => Transaction(
    id: row['id'] as String,
    type: EntryType.values.byName(row['type'] as String),
    categoryId: row['category_id'] as String,
    amount: row['amount'] as int,
    date: DateTime.parse(row['date'] as String),
    note: row['note'] as String,
    moneyAccountId: row['money_account_id'] as String?,
  );
}
