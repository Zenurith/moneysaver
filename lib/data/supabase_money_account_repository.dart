import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/money_accounts/model/account_record.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/money_accounts/model/money_account_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseMoneyAccountRepository implements MoneyAccountRepository {
  static const _messages = {
    '23505': 'You already have an account with this name.',
    'PGRST116': 'This account no longer exists.',
    // Raised by the database function.
    'MS005': 'This account no longer exists.',
  };
  final SupabaseClient _client;
  const SupabaseMoneyAccountRepository(this._client);

  SupabaseQueryBuilder get _accounts => _client.from('money_accounts');
  SupabaseQueryBuilder get _transfers => _client.from('money_transfers');
  SupabaseQueryBuilder get _corrections => _client.from('money_corrections');

  @override
  Future<List<MoneyAccount>> loadAccounts() => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>('money_account_balances');
    return rows.cast<Map<String, dynamic>>().map(_account).toList();
  });

  @override
  Future<AccountRecordPage> loadHistory(
    String accountId, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'money_account_history',
      params: {
        'p_money_account_id': accountId,
        'p_offset': offset,
        // One more tells whether there is another page.
        'p_limit': limit + 1,
      },
    );
    return (
      items: rows
          .take(limit)
          .cast<Map<String, dynamic>>()
          .map(_record)
          .toList(),
      hasMore: rows.length > limit,
    );
  });

  @override
  Future<void> addAccount(String id, MoneyAccountDraft draft) => guardSupabase(
    () async => await _accounts.upsert({'id': id, ..._row(draft)}),
    messages: _messages,
  );

  @override
  Future<void> updateAccount(String id, MoneyAccountDraft draft) =>
      guardSupabase(
        // Selecting the row makes an update that matches nothing fail.
        () async => await _accounts
            .update(_row(draft))
            .eq('id', id)
            .select('id')
            .single(),
        messages: _messages,
      );

  @override
  Future<void> deleteAccount(String id) =>
      guardSupabase(() async => await _accounts.delete().eq('id', id));

  @override
  Future<void> addTransfer(String id, MoneyTransferDraft draft) =>
      guardSupabase(
        () async => await _transfers.upsert({
          'id': id,
          'from_account_id': draft.fromId,
          'to_account_id': draft.toId,
          'amount': draft.amount,
          'date': dateOf(draft.date),
        }),
        messages: const {
          '23503': 'One of these accounts no longer exists. Choose another.',
        },
      );

  @override
  Future<void> deleteTransfer(String id) =>
      guardSupabase(() async => await _transfers.delete().eq('id', id));

  @override
  Future<void> correct(
    String id,
    String accountId, {
    required int balance,
    required DateTime date,
  }) => guardSupabase(
    () async => await _client.rpc<void>(
      'correct_money_balance',
      params: {
        'p_correction_id': id,
        'p_money_account_id': accountId,
        'p_balance': balance,
        'p_date': dateOf(date),
      },
    ),
    messages: _messages,
  );

  @override
  Future<void> deleteCorrection(String id) =>
      guardSupabase(() async => await _corrections.delete().eq('id', id));

  static Map<String, Object> _row(MoneyAccountDraft draft) => {
    'name': draft.name,
    'kind': draft.kind.name,
    'opening_balance': draft.opening,
  };

  static MoneyAccount _account(Map<String, dynamic> row) => MoneyAccount(
    id: row['id'] as String,
    name: row['name'] as String,
    kind: MoneyAccountKind.values.byName(row['kind'] as String),
    opening: row['opening_balance'] as int,
    balance: row['balance'] as int,
  );

  static AccountRecord _record(Map<String, dynamic> row) => AccountRecord(
    id: row['id'] as String,
    kind: RecordKind.values.byName(row['kind'] as String),
    amount: row['amount'] as int,
    date: DateTime.parse(row['date'] as String),
    note: row['note'] as String,
    categoryId: row['category_id'] as String?,
    otherAccountId: row['other_account_id'] as String?,
    balance: row['balance'] as int,
    monthIn: row['month_in'] as int,
    monthOut: row['month_out'] as int,
    monthEnd: row['month_end'] as int,
  );
}
