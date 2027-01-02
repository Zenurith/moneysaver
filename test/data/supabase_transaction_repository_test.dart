import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_transaction_repository.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/models/finance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? body;
  late int status;
  late http.Request sent;
  late SupabaseClient client;
  late SupabaseTransactionRepository repository;
  setUp(() {
    body = <Object>[];
    status = 200;
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          body == null ? '' : jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    repository = SupabaseTransactionRepository(client);
  });
  tearDown(() => client.dispose());

  Map<String, Object> row(String id) => {
    'id': id,
    'type': 'income',
    'category_id': 'c1',
    'amount': 1550,
    'date': '2026-12-24',
    'note': 'Bonus',
    'money_account_id': 'm1',
  };
  final draft = TransactionDraft(
    type: EntryType.expense,
    categoryId: 'c1',
    amount: 1550,
    date: DateTime(2026, 12, 24, 23, 30),
    note: 'Lunch',
    moneyAccountId: 'm1',
  );
  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('only a missing answer counts as offline', () async {
    status = 409;
    body = {'code': '23503', 'message': 'raw'};
    await expectLater(
      repository.add('1', draft),
      throwsA(isNot(isA<OfflineFailure>())),
    );
    final offline = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((_) => throw http.ClientException('down')),
    );
    addTearDown(offline.dispose);
    await expectLater(
      SupabaseTransactionRepository(offline).add('1', draft),
      throwsA(isA<OfflineFailure>()),
    );
  });

  test('reads rows and detects another page', () async {
    body = [row('1'), row('2'), row('3')];
    final page = await repository.load(
      const TransactionFilter(),
      offset: 0,
      limit: 2,
    );
    expect(page.hasMore, isTrue);
    expect(page.items.map((t) => t.id), ['1', '2']);
    final first = page.items.first;
    expect(first.amount, 1550);
    expect(first.type, EntryType.income);
    expect(first.moneyAccountId, 'm1');
    expect(first.date, DateTime(2026, 12, 24));
  });

  test('sends every filter, newest first', () async {
    await repository.load(
      TransactionFilter(
        month: DateTime(2026, 12),
        type: EntryType.expense,
        categoryId: 'c1',
        moneyAccountId: 'm1',
        query: r'50%_\',
      ),
      offset: 50,
      limit: 50,
    );
    final query = sent.url.queryParametersAll;
    expect(query['date'], ['gte.2026-12-01', 'lt.2027-01-01']);
    expect(query['type'], ['eq.expense']);
    expect(query['category_id'], ['eq.c1']);
    expect(query['money_account_id'], ['eq.m1']);
    expect(query['note'], [r'ilike.%50\%\_\\%']);
    expect(query['order']!.single, startsWith('date.desc'));
    expect(query['offset'], ['50']);
    expect(query['limit'], ['51']);
  });

  test('adding is a repeatable upsert without an owner', () async {
    body = null;
    status = 201;
    await repository.add('t1', draft);
    expect(sent.method, 'POST');
    expect(sent.headers['Prefer'], contains('resolution=merge-duplicates'));
    expect(jsonDecode(sent.body), {
      'id': 't1',
      'type': 'expense',
      'category_id': 'c1',
      'amount': 1550,
      'date': '2026-12-24',
      'note': 'Lunch',
      'money_account_id': 'm1',
    });
  });

  test('updates and deletes only the chosen transaction', () async {
    body = {'id': 't1'};
    await repository.update('t1', draft);
    expect(sent.method, 'PATCH');
    expect(sent.url.queryParameters['id'], 'eq.t1');
    body = null;
    status = 204;
    await repository.delete('t1');
    expect(sent.url.path, endsWith('/rpc/delete_transaction'));
    expect(jsonDecode(sent.body), {'p_transaction_id': 't1'});
  });

  test('explains database errors', () async {
    status = 409;
    body = {'code': '23503', 'message': 'raw'};
    await expectLater(repository.add('t1', draft), fails('Choose another'));
    status = 406;
    body = {'code': 'PGRST116', 'message': 'raw'};
    await expectLater(repository.update('t1', draft), fails('no longer'));
  });

  test('explains that a debt or bill payment keeps its type', () async {
    status = 400;
    body = {'code': 'MS010', 'message': 'raw'};
    await expectLater(repository.update('t1', draft), fails('payment'));
  });
}
