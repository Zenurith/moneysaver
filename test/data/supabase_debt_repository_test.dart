import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_debt_repository.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? reply;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseDebtRepository repository;
  setUp(() {
    reply = null;
    status = 200;
    sent = [];
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent.add(request);
        return http.Response(
          reply == null ? '' : jsonEncode(reply),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    repository = SupabaseDebtRepository(client);
  });
  tearDown(() => client.dispose());

  const draft = DebtDraft(
    name: 'Car',
    kind: DebtKind.loan,
    owed: 500,
    rate: 450,
    monthlyPayment: 100,
  );

  test('reads what is still owed', () async {
    reply = [
      {
        'id': 'd',
        'name': 'Car',
        'kind': 'person',
        'owed': 500,
        'owed_amount': 700,
        'owed_set_at': '2026-12-24T01:02:03.123456+00:00',
        'interest_rate': 0,
        'monthly_payment': null,
        'bill_id': null,
        'interest': 20,
        'entered_on': '2026-12-24',
        'started_owed': 900,
        'paid_total': 420,
      },
    ];
    final debt = (await repository.loadDebts()).single;
    expect(sent.single.url.path, endsWith('/rpc/debt_balances'));
    expect((debt.owed, debt.enteredOwed, debt.billId), (500, 700, null));
    expect((debt.kind, debt.monthlyPayment), (DebtKind.person, null));
    expect((debt.interest, debt.enteredOn), (20, DateTime(2026, 12, 24)));
    expect((debt.startedOwed, debt.paid, debt.cleared), (900, 420, 400));
  });

  test('reads the payments of a debt', () async {
    reply = [
      {
        'id': 'p',
        'from_bill': true,
        'created_at': '2026-12-25T01:02:03.123456+00:00',
        'transactions': {
          'amount': 200,
          'date': '2026-12-25',
          'category_id': 'c',
        },
        'bill_payments': {'bill_id': 'b'},
      },
      {
        'id': 'q',
        'from_bill': false,
        'created_at': '2026-12-24T01:02:03+00:00',
        'transactions': {
          'amount': 100,
          'date': '2026-12-24',
          'category_id': 'c',
        },
        'bill_payments': null,
      },
    ];
    final [bill, extra] = await repository.loadPayments('d');
    expect((bill.amount, bill.paidOn), (200, DateTime(2026, 12, 25)));
    expect((bill.fromBill, bill.billId, bill.categoryId), (true, 'b', 'c'));
    expect(bill.recordedAt, DateTime.utc(2026, 12, 25, 1, 2, 3, 123, 456));
    expect((extra.fromBill, extra.billId), (false, null));
    expect(sent.single.url.path, endsWith('/debt_payments'));
    expect(sent.single.url.queryParameters['debt_id'], 'eq.d');
  });

  test('sends the amount only when it is meant to change', () async {
    reply = {'id': 'd'};
    await repository.update('d', draft);
    await repository.setOwed('d', 400, today: DateTime(2026, 12, 25));
    await repository.add('d', draft, today: DateTime(2026, 12, 26));
    final [edit, balance, added] = [
      for (final request in sent) jsonDecode(request.body) as Map,
    ];
    expect(edit.containsKey('owed_amount'), isFalse);
    expect(edit.containsKey('entered_on'), isFalse);
    expect(edit.containsKey('bill_id'), isTrue, reason: 'null unlinks it');
    expect(balance, {'owed_amount': 400, 'entered_on': '2026-12-25'});
    expect((added['owed_amount'], added['entered_on']), (500, '2026-12-26'));
    expect(added['kind'], 'loan');
  });

  test('records and undoes a payment', () async {
    await repository.pay(
      'p',
      'd',
      amount: 5,
      paidOn: DateTime(2026, 12, 25),
      categoryId: 'c',
    );
    await repository.undoPayment('p');
    expect(sent.first.url.path, endsWith('/rpc/pay_debt'));
    expect(jsonDecode(sent.first.body), {
      'p_payment_id': 'p',
      'p_debt_id': 'd',
      'p_category_id': 'c',
      'p_amount': 5,
      'p_paid_on': '2026-12-25',
      'p_money_account_id': null,
    });
    expect(sent.last.url.path, endsWith('/rpc/undo_debt_payment'));
    expect(jsonDecode(sent.last.body), {'p_payment_id': 'p'});
  });

  test('saves and deletes a debt together with its bill', () async {
    final bill = NewDebtBill(categoryId: 'c', dueDate: DateTime(2027, 1, 31));
    await repository.saveWithBill(
      'd',
      draft,
      bill,
      billId: 'b',
      today: DateTime(2026, 12, 25),
    );
    await repository.saveWithBill('d', draft, bill, billId: 'b');
    await repository.deleteWithBill('d');
    final [added, edited, deleted] = [
      for (final request in sent) jsonDecode(request.body) as Map,
    ];
    const both = {
      'p_debt_id': 'd',
      'p_bill_id': 'b',
      'p_name': 'Car',
      'p_kind': 'loan',
      'p_interest_rate': 450,
      'p_monthly_payment': 100,
      'p_category_id': 'c',
      'p_due_date': '2027-01-31',
    };
    expect(added, {...both, 'p_owed': 500, 'p_today': '2026-12-25'});
    expect(edited, both, reason: 'an edit leaves the amount owed alone');
    expect(sent.first.url.path, endsWith('/rpc/save_debt_with_bill'));
    expect(sent.last.url.path, endsWith('/rpc/delete_debt_with_bill'));
    expect(deleted, {'p_debt_id': 'd'});
  });

  test('explains a bill that already pays another debt', () async {
    status = 409;
    reply = {'code': '23505', 'message': 'duplicate'};
    await expectLater(
      repository.add('d', draft, today: DateTime(2026)),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.message,
          'message',
          contains('another debt'),
        ),
      ),
    );
  });
}
