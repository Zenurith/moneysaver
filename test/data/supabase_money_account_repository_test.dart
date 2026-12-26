import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_money_account_repository.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? body;
  late int status;
  late http.Request sent;
  late SupabaseClient client;
  late SupabaseMoneyAccountRepository repository;
  setUp(() {
    body = null;
    status = 201;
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
    repository = SupabaseMoneyAccountRepository(client);
  });
  tearDown(() => client.dispose());

  const draft = MoneyAccountDraft(
    name: 'TNG',
    kind: MoneyAccountKind.ewallet,
    opening: 500,
  );
  final transfer = MoneyTransferDraft(
    fromId: 'a',
    toId: 'b',
    amount: 100,
    date: DateTime(2026, 12, 24, 23),
  );
  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('reads balances from the database function', () async {
    status = 200;
    body = [
      {
        'id': 'a',
        'name': 'TNG',
        'kind': 'ewallet',
        'opening_balance': 500,
        'balance': -20,
      },
    ];
    final account = (await repository.loadAccounts()).single;
    expect(sent.url.path, endsWith('/rpc/money_account_balances'));
    expect(account.kind, MoneyAccountKind.ewallet);
    expect(account.opening, 500);
    expect(account.balance, -20);
  });

  test('reads transfers of a deleted account, newest first', () async {
    status = 200;
    body = [
      {
        'id': 't',
        'from_account_id': null,
        'to_account_id': 'b',
        'amount': 100,
        'date': '2026-12-24',
      },
    ];
    final loaded = (await repository.loadTransfers()).single;
    expect(loaded.fromId, isNull);
    expect(loaded.toId, 'b');
    expect(loaded.date, DateTime(2026, 12, 24));
    expect(sent.url.queryParameters['order'], startsWith('date.desc'));
    expect(sent.url.queryParameters['limit'], '100');
  });

  test('corrects through the database function', () async {
    Future<void> correct() => repository.correct(
      'c',
      'a',
      balance: 0,
      date: DateTime(2026, 12, 24, 23),
    );
    await correct();
    expect(sent.url.path, endsWith('/rpc/correct_money_balance'));
    expect(jsonDecode(sent.body), {
      'p_correction_id': 'c',
      'p_money_account_id': 'a',
      'p_balance': 0,
      'p_date': '2026-12-24',
    });
    status = 400;
    body = {'code': 'MS005', 'message': 'raw'};
    await expectLater(correct(), fails('no longer exists'));
  });

  test('reads and deletes corrections', () async {
    status = 200;
    body = [
      {
        'id': 'c',
        'money_account_id': 'a',
        'amount': -500,
        'date': '2026-12-24',
      },
    ];
    final correction = (await repository.loadCorrections()).single;
    expect(correction.accountId, 'a');
    expect(correction.amount, -500);
    expect(sent.url.queryParameters['order'], startsWith('date.desc'));
    body = null;
    status = 204;
    await repository.deleteCorrection('c');
    expect(sent.method, 'DELETE');
    expect(sent.url.path, endsWith('/money_corrections'));
    expect(sent.url.queryParameters['id'], 'eq.c');
  });

  test('adding is a repeatable upsert without an owner', () async {
    await repository.addAccount('a', draft);
    expect(sent.headers['Prefer'], contains('resolution=merge-duplicates'));
    expect(jsonDecode(sent.body), {
      'id': 'a',
      'name': 'TNG',
      'kind': 'ewallet',
      'opening_balance': 500,
    });
    await repository.addTransfer('t', transfer);
    expect(sent.headers['Prefer'], contains('resolution=merge-duplicates'));
    expect(jsonDecode(sent.body), {
      'id': 't',
      'from_account_id': 'a',
      'to_account_id': 'b',
      'amount': 100,
      'date': '2026-12-24',
    });
  });

  test('changes and deletes only the chosen row', () async {
    status = 200;
    body = {'id': 'a'};
    await repository.updateAccount('a', draft);
    expect(sent.method, 'PATCH');
    expect(sent.url.queryParameters['id'], 'eq.a');
    body = null;
    status = 204;
    await repository.deleteAccount('a');
    expect(sent.method, 'DELETE');
    expect(sent.url.queryParameters['id'], 'eq.a');
    await repository.deleteTransfer('t');
    expect(sent.url.path, endsWith('/money_transfers'));
    expect(sent.url.queryParameters['id'], 'eq.t');
  });

  test('explains database errors', () async {
    status = 409;
    body = {'code': '23505', 'message': 'raw'};
    await expectLater(repository.addAccount('a', draft), fails('this name'));
    body = {'code': '23503', 'message': 'raw'};
    await expectLater(
      repository.addTransfer('t', transfer),
      fails('no longer'),
    );
  });
}
