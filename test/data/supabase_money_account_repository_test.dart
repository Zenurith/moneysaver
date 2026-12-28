import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_money_account_repository.dart';
import 'package:pratical/features/money_accounts/model/account_record.dart';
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

  test('reads a page of the history, and whether there is more', () async {
    status = 200;
    Map<String, Object?> row(String id, String kind) => {
      'id': id,
      'kind': kind,
      'amount': -100,
      'date': '2026-12-24',
      'note': '',
      'category_id': null,
      'other_account_id': null,
      'balance': 400,
      'month_in': 50,
      'month_out': 100,
      'month_end': 400,
    };
    body = [row('t', 'transfer'), row('c', 'correction')];
    var page = await repository.loadHistory('a', offset: 50, limit: 1);
    expect(sent.url.path, endsWith('/rpc/money_account_history'));
    expect(jsonDecode(sent.body), {
      'p_money_account_id': 'a',
      'p_offset': 50,
      'p_limit': 2,
    });
    expect(page.hasMore, isTrue);
    final record = page.items.single;
    expect(record.kind, RecordKind.transfer);
    expect(record.otherAccountId, isNull, reason: 'a deleted account');
    expect(record.date, DateTime(2026, 12, 24));
    expect((record.balance, record.monthStart), (400, 450));
    page = await repository.loadHistory('a', offset: 0, limit: 2);
    expect(page.hasMore, isFalse);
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

  test('deletes a correction', () async {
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
