import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/bills/model/bill.dart';
import '../features/bills/model/bill_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseBillRepository implements BillRepository {
  static const _messages = {
    '23503':
        'This category or account is no longer available. '
        'Choose another one.',
    'PGRST116': 'This bill no longer exists.',
    // Raised by the database functions.
    'MS001': 'This bill was already paid or has changed. Refresh and check it.',
    'MS002': 'Only the latest payment can be undone. Refresh and check it.',
  };
  final SupabaseClient _client;
  const SupabaseBillRepository(this._client);

  SupabaseQueryBuilder get _bills => _client.from('bills');

  @override
  Future<List<Bill>> loadBills() => guardSupabase(
    () async =>
        (await _bills
                .select(
                  'id, name, category_id, amount, repeat, due_date, created_at',
                )
                .order('due_date', ascending: true, nullsFirst: false)
                .order('created_at', ascending: true))
            .map(_bill)
            .toList(),
  );

  @override
  Future<List<BillPayment>> loadPayments(String billId) => guardSupabase(
    () async =>
        (await _client
                .from('bill_payments')
                .select('id, due_date, transactions(amount, date)')
                .eq('bill_id', billId)
                .order('created_at', ascending: false)
                .limit(BillRepository.maxPayments))
            .map(_payment)
            .toList(),
  );

  @override
  Future<int> loadPaidTotal({
    required DateTime from,
    required DateTime before,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('bill_payments')
        .select('transactions!inner(amount)')
        .gte('transactions.date', dateOf(from))
        .lt('transactions.date', dateOf(before));
    return rows.fold<int>(
      0,
      (sum, row) =>
          sum +
          ((row['transactions'] as Map<String, dynamic>)['amount'] as int),
    );
  });

  @override
  Future<void> add(String id, BillDraft draft) => guardSupabase(
    () async => await _bills.upsert({'id': id, ..._row(draft)}),
    messages: _messages,
  );

  @override
  Future<void> update(String id, BillDraft draft) => _update(id, _row(draft));

  @override
  Future<void> end(String id) => _update(id, {'due_date': null});

  Future<void> _update(String id, Map<String, Object?> values) => guardSupabase(
    // Selecting the row makes an update that matches nothing fail.
    () async => await _bills.update(values).eq('id', id).select('id').single(),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) =>
      guardSupabase(() async => await _bills.delete().eq('id', id));

  @override
  Future<void> pay(
    String paymentId,
    Bill bill, {
    required int amount,
    required DateTime paidOn,
    String? moneyAccountId,
  }) => guardSupabase(
    () async => await _client.rpc<void>(
      'pay_bill',
      params: {
        'p_payment_id': paymentId,
        'p_bill_id': bill.id,
        'p_due_date': _date(bill.dueDate),
        'p_amount': amount,
        'p_paid_on': dateOf(paidOn),
        'p_money_account_id': moneyAccountId,
      },
    ),
    messages: _messages,
  );

  @override
  Future<void> undoPayment(String paymentId) => guardSupabase(
    () async => await _client.rpc<void>(
      'undo_bill_payment',
      params: {'p_payment_id': paymentId},
    ),
    messages: _messages,
  );

  static String? _date(DateTime? date) => date == null ? null : dateOf(date);

  static Map<String, Object> _row(BillDraft draft) => {
    'name': draft.name,
    'category_id': draft.categoryId,
    'amount': draft.amount,
    'repeat': draft.repeat.name,
    if (draft.dueDate case final date?) ...{
      'due_date': dateOf(date),
      'due_day': date.day,
    },
  };

  static Bill _bill(Map<String, dynamic> row) => Bill(
    id: row['id'] as String,
    name: row['name'] as String,
    categoryId: row['category_id'] as String,
    amount: row['amount'] as int,
    repeat: BillRepeat.values.byName(row['repeat'] as String),
    dueDate: switch (row['due_date']) {
      final String date => DateTime.parse(date),
      _ => null,
    },
    addedAt: DateTime.parse(row['created_at'] as String),
  );

  static BillPayment _payment(Map<String, dynamic> row) {
    final transaction = row['transactions'] as Map<String, dynamic>?;
    return BillPayment(
      id: row['id'] as String,
      dueDate: DateTime.parse(row['due_date'] as String),
      amount: transaction?['amount'] as int?,
      paidOn: transaction == null
          ? null
          : DateTime.parse(transaction['date'] as String),
    );
  }
}
