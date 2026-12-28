import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/debts/model/debt.dart';
import '../features/debts/model/debt_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseDebtRepository implements DebtRepository {
  static const _messages = {
    'PGRST116': 'This debt no longer exists.',
    '23505': 'This bill already pays another debt.',
    '23503': 'This bill no longer exists.',
  };
  static const _paymentMessages = {
    '23503':
        'This category or account is no longer available. '
        'Choose another one.',
    // Raised by the database functions.
    'MS002': 'Only the latest payment of a bill can be undone.',
    'MS006': 'This debt no longer exists.',
    'MS007':
        'This payment is older than the balance you entered. Refresh and '
        'check it.',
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
  Future<List<DebtPayment>> loadPayments(String id) => guardSupabase(() async {
    final rows = await _client
        .from('debt_payments')
        .select(
          'id, from_bill, created_at, '
          'transactions(amount, date, category_id), bill_payments(bill_id)',
        )
        .eq('debt_id', id)
        .order('created_at', ascending: false)
        .limit(DebtRepository.maxPayments);
    return rows.map(_payment).toList();
  });

  @override
  Future<void> add(String id, DebtDraft draft, {required DateTime today}) =>
      guardSupabase(
        () async => await _debts.upsert({
          'id': id,
          ..._row(draft),
          'owed_amount': draft.owed,
          'entered_on': dateOf(today),
        }),
        messages: _messages,
      );

  @override
  Future<void> update(String id, DebtDraft draft) => _update(id, _row(draft));

  @override
  Future<void> saveWithBill(
    String id,
    DebtDraft draft,
    NewDebtBill bill, {
    required String billId,
    DateTime? today,
  }) => guardSupabase(
    () async => await _client.rpc<void>(
      'save_debt_with_bill',
      params: {
        'p_debt_id': id,
        'p_bill_id': billId,
        'p_name': draft.name,
        'p_kind': draft.kind.name,
        'p_interest_rate': draft.rate,
        'p_monthly_payment': draft.monthlyPayment,
        'p_category_id': bill.categoryId,
        'p_due_date': dateOf(bill.dueDate),
        if (today != null) ...{'p_owed': draft.owed, 'p_today': dateOf(today)},
      },
    ),
    messages: const {
      '23503': 'This category is no longer available. Choose another one.',
      'MS006': 'This debt no longer exists.',
    },
  );

  @override
  Future<void> setOwed(String id, int owed, {required DateTime today}) =>
      _update(id, {'owed_amount': owed, 'entered_on': dateOf(today)});

  Future<void> _update(String id, Map<String, Object?> values) => guardSupabase(
    // Selecting the row makes an update that matches nothing fail.
    () async => await _debts.update(values).eq('id', id).select('id').single(),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) =>
      guardSupabase(() async => await _debts.delete().eq('id', id));

  @override
  Future<void> deleteWithBill(String id) => guardSupabase(
    () async => await _client.rpc<void>(
      'delete_debt_with_bill',
      params: {'p_debt_id': id},
    ),
  );

  @override
  Future<void> pay(
    String paymentId,
    String id, {
    required int amount,
    required DateTime paidOn,
    required String categoryId,
    String? moneyAccountId,
  }) => guardSupabase(
    () async => await _client.rpc<void>(
      'pay_debt',
      params: {
        'p_payment_id': paymentId,
        'p_debt_id': id,
        'p_category_id': categoryId,
        'p_amount': amount,
        'p_paid_on': dateOf(paidOn),
        'p_money_account_id': moneyAccountId,
      },
    ),
    messages: _paymentMessages,
  );

  @override
  Future<void> undoPayment(String paymentId) => guardSupabase(
    () async => await _client.rpc<void>(
      'undo_debt_payment',
      params: {'p_payment_id': paymentId},
    ),
    messages: _paymentMessages,
  );

  static Map<String, Object?> _row(DebtDraft draft) => {
    'name': draft.name,
    'kind': draft.kind.name,
    'interest_rate': draft.rate,
    'monthly_payment': draft.monthlyPayment,
    'bill_id': draft.billId,
  };

  static DebtPayment _payment(Map<String, dynamic> row) {
    final transaction = row['transactions'] as Map<String, dynamic>;
    final billPayment = row['bill_payments'] as Map<String, dynamic>?;
    return DebtPayment(
      id: row['id'] as String,
      categoryId: transaction['category_id'] as String,
      amount: transaction['amount'] as int,
      paidOn: DateTime.parse(transaction['date'] as String),
      recordedAt: DateTime.parse(row['created_at'] as String),
      fromBill: row['from_bill'] as bool,
      billId: billPayment?['bill_id'] as String?,
    );
  }

  static Debt _debt(Map<String, dynamic> row) => Debt(
    id: row['id'] as String,
    name: row['name'] as String,
    kind: DebtKind.values.byName(row['kind'] as String),
    owed: row['owed'] as int,
    interest: row['interest'] as int,
    enteredOwed: row['owed_amount'] as int,
    enteredAt: DateTime.parse(row['owed_set_at'] as String),
    enteredOn: DateTime.parse(row['entered_on'] as String),
    startedOwed: row['started_owed'] as int,
    paid: row['paid_total'] as int,
    rate: row['interest_rate'] as int,
    monthlyPayment: row['monthly_payment'] as int?,
    billId: row['bill_id'] as String?,
  );
}
