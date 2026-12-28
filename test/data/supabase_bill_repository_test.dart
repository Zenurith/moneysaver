import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_bill_repository.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? reply;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseBillRepository repository;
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
    repository = SupabaseBillRepository(client);
  });
  tearDown(() => client.dispose());

  final bill = Bill(
    id: 'b1',
    name: 'Rent',
    categoryId: 'c1',
    amount: 5000,
    repeat: BillRepeat.monthly,
    dueDate: DateTime(2026, 12, 31),
  );
  Future<void> pay() => repository.pay(
    'p1',
    bill,
    amount: 5100,
    paidOn: DateTime(2026, 12, 24),
    moneyAccountId: 'm1',
  );
  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('reads bills, with paid ones last', () async {
    const row = {
      'name': 'Rent',
      'category_id': 'c1',
      'amount': 5,
      'created_at': '2026-12-24T01:02:03+00:00',
    };
    reply = [
      {'id': 'b1', ...row, 'repeat': 'yearly', 'due_date': '2027-01-31'},
      {'id': 'b2', ...row, 'repeat': 'none', 'due_date': null},
    ];
    final bills = await repository.loadBills();
    expect(bills.first.repeat, BillRepeat.yearly);
    expect(bills.first.dueDate, DateTime(2027, 1, 31));
    expect(bills.last.dueDate, isNull);
    expect(bills.last.addedAt, DateTime.utc(2026, 12, 24, 1, 2, 3));
    expect(
      sent.single.url.queryParameters['order'],
      startsWith('due_date.asc.nullslast'),
    );
  });

  test('reads payments whose transaction is gone', () async {
    reply = [
      {
        'id': 'p2',
        'due_date': '2026-12-31',
        'transactions': {'amount': 7, 'date': '2026-12-24'},
      },
      {'id': 'p1', 'due_date': '2026-11-30', 'transactions': null},
    ];
    final payments = await repository.loadPayments('b1');
    expect(payments.first.amount, 7);
    expect(payments.first.paidOn, DateTime(2026, 12, 24));
    expect(payments.last.amount, isNull);
    expect(payments.last.dueDate, DateTime(2026, 11, 30));
    expect(sent.single.url.queryParameters['bill_id'], 'eq.b1');
  });

  test('adds up what was paid through bills', () async {
    reply = [
      {
        'transactions': {'amount': 7},
      },
      {
        'transactions': {'amount': 5},
      },
    ];
    final total = await repository.loadPaidTotal(
      from: DateTime(2026, 9),
      before: DateTime(2026, 12),
    );
    expect(total, 12);
    final query = sent.single.url.queryParametersAll;
    expect(query['select'], ['transactions!inner(amount)']);
    expect(query['transactions.date'], ['gte.2026-09-01', 'lt.2026-12-01']);
  });

  test('remembers the chosen day, and keeps the date when not given', () async {
    reply = {'id': 'b1'};
    const same = BillDraft(
      name: 'Rent',
      categoryId: 'c1',
      amount: 5000,
      repeat: BillRepeat.monthly,
    );
    await repository.add(
      'b1',
      BillDraft(
        name: 'Rent',
        categoryId: 'c1',
        amount: 5000,
        repeat: BillRepeat.monthly,
        dueDate: DateTime(2026, 12, 31),
      ),
    );
    await repository.update('b1', same);
    const row = {
      'name': 'Rent',
      'category_id': 'c1',
      'amount': 5000,
      'repeat': 'monthly',
    };
    expect(
      sent.first.headers['Prefer'],
      contains('resolution=merge-duplicates'),
    );
    expect(jsonDecode(sent.first.body), {
      'id': 'b1',
      ...row,
      'due_date': '2026-12-31',
      'due_day': 31,
    });
    expect(jsonDecode(sent.last.body), row);
  });

  test('pays the due date the user saw, and undoes', () async {
    await pay();
    await repository.undoPayment('p1');
    expect(sent.first.url.path, endsWith('/rpc/pay_bill'));
    expect(jsonDecode(sent.first.body), {
      'p_payment_id': 'p1',
      'p_bill_id': 'b1',
      'p_due_date': '2026-12-31',
      'p_amount': 5100,
      'p_paid_on': '2026-12-24',
      'p_money_account_id': 'm1',
    });
    expect(sent.last.url.path, endsWith('/rpc/undo_bill_payment'));
    expect(jsonDecode(sent.last.body), {'p_payment_id': 'p1'});
  });

  test('explains refused payments', () async {
    status = 400;
    reply = {'code': 'MS001', 'message': 'raw'};
    await expectLater(pay(), fails('already paid'));
    reply = {'code': 'MS002', 'message': 'raw'};
    await expectLater(repository.undoPayment('p1'), fails('Only the latest'));
  });

  test('ends a bill by taking only its due date away', () async {
    reply = {'id': 'b1'};
    await repository.end('b1');
    expect(jsonDecode(sent.single.body), {'due_date': null});
    expect(sent.single.url.queryParameters['id'], 'eq.b1');
  });
}
