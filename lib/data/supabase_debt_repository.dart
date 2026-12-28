import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/debts/model/debt.dart';
import '../features/debts/model/debt_repository.dart';
import 'supabase_guard.dart';

class SupabaseDebtRepository implements DebtRepository {
  static const _messages = {
    'PGRST116': 'This debt no longer exists.',
    '23505': 'This bill already pays another debt.',
    '23503': 'This bill no longer exists.',
  };
  final SupabaseClient _client;
  const SupabaseDebtRepository(this._client);

  SupabaseQueryBuilder get _debts => _client.from('debts');

  @override
  Future<List<Debt>> loadDebts() => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>('debt_balances');
    return rows.cast<Map<String, dynamic>>().map(_debt).toList();
  });

  @override
  Future<List<DebtPayment>> loadPayments(Debt debt) => guardSupabase(() async {
    final rows = await _client
        .from('bill_payments')
        // Payments whose transaction was deleted do not count.
        .select('transactions!inner(amount, date)')
        .eq('bill_id', debt.billId!)
        .gt('created_at', debt.enteredAt.toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .limit(DebtRepository.maxPayments);
    return [
      for (final row in rows)
        _payment(row['transactions'] as Map<String, dynamic>),
    ];
  });

  @override
  Future<void> add(String id, DebtDraft draft) => guardSupabase(
    () async => await _debts.upsert({
      'id': id,
      ..._row(draft),
      'owed_amount': draft.owed,
    }),
    messages: _messages,
  );

  @override
  Future<void> update(String id, DebtDraft draft, {required bool setOwed}) =>
      guardSupabase(
        // Selecting the row makes an update that matches nothing fail.
        () async => await _debts
            .update({..._row(draft), if (setOwed) 'owed_amount': draft.owed})
            .eq('id', id)
            .select('id')
            .single(),
        messages: _messages,
      );

  @override
  Future<void> delete(String id) =>
      guardSupabase(() async => await _debts.delete().eq('id', id));

  static Map<String, Object?> _row(DebtDraft draft) => {
    'name': draft.name,
    'kind': draft.kind.name,
    'interest_rate': draft.rate,
    'monthly_payment': draft.monthlyPayment,
    'bill_id': draft.billId,
  };

  static DebtPayment _payment(Map<String, dynamic> row) => DebtPayment(
    amount: row['amount'] as int,
    paidOn: DateTime.parse(row['date'] as String),
  );

  static Debt _debt(Map<String, dynamic> row) => Debt(
    id: row['id'] as String,
    name: row['name'] as String,
    kind: DebtKind.values.byName(row['kind'] as String),
    owed: row['owed'] as int,
    interest: row['interest'] as int,
    enteredOwed: row['owed_amount'] as int,
    enteredAt: DateTime.parse(row['owed_set_at'] as String),
    rate: row['interest_rate'] as int,
    monthlyPayment: row['monthly_payment'] as int?,
    billId: row['bill_id'] as String?,
  );
}
