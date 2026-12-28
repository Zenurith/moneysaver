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
      },
    ];
    final debt = (await repository.loadDebts()).single;
    expect(sent.single.url.path, endsWith('/rpc/debt_balances'));
    expect((debt.owed, debt.enteredOwed, debt.billId), (500, 700, null));
    expect((debt.kind, debt.monthlyPayment), (DebtKind.person, null));
    expect(debt.interest, 20);
  });

  test('asks only for payments since the amount was entered', () async {
    reply = [
      {
        'transactions': {'amount': 200, 'date': '2026-12-25'},
      },
    ];
    final payment = (await repository.loadPayments(
      Debt(
        id: 'd',
        name: 'Car',
        kind: DebtKind.loan,
        owed: 500,
        enteredOwed: 700,
        enteredAt: DateTime.parse('2026-12-24T01:02:03.123456+00:00'),
        rate: 0,
        monthlyPayment: 100,
        billId: 'b',
      ),
    )).single;
    expect((payment.amount, payment.paidOn), (200, DateTime(2026, 12, 25)));
    final query = sent.single.url.queryParameters;
    expect(query['bill_id'], 'eq.b');
    expect(query['created_at'], 'gt.2026-12-24T01:02:03.123456Z');
  });

  test('sends the amount only when it is meant to change', () async {
    reply = {'id': 'd'};
    await repository.update('d', draft, setOwed: false);
    await repository.update('d', draft, setOwed: true);
    final [first, second] = [
      for (final request in sent) jsonDecode(request.body) as Map,
    ];
    expect(first.containsKey('owed_amount'), isFalse);
    expect(first.containsKey('bill_id'), isTrue, reason: 'null unlinks it');
    expect(second['owed_amount'], 500);
    expect(second['kind'], 'loan');
  });

  test('explains a bill that already pays another debt', () async {
    status = 409;
    reply = {'code': '23505', 'message': 'duplicate'};
    await expectLater(
      repository.add('d', draft),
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
