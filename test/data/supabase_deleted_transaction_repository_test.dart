import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_deleted_transaction_repository.dart';
import 'package:pratical/models/finance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? body;
  late int status;
  late http.Request sent;
  late SupabaseClient client;
  late SupabaseDeletedTransactionRepository repository;
  setUp(() {
    body = null;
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
    repository = SupabaseDeletedTransactionRepository(client);
  });
  tearDown(() => client.dispose());

  test('reads what can be restored', () async {
    body = [
      {
        'id': 't',
        'type': 'income',
        'amount': 500,
        'date': '2026-12-24',
        'note': 'Bonus',
        'category_id': 'c',
        'category_name': 'Salary',
        'category_icon': 'work',
        'category_color': '#000000',
        'days_left': 12,
      },
    ];
    final item = (await repository.load()).single;
    expect(sent.url.path, endsWith('/rpc/recently_deleted_transactions'));
    expect((item.amount, item.note, item.daysLeft), (500, 'Bonus', 12));
    expect(item.date, DateTime(2026, 12, 24));
    expect(item.category.name, 'Salary');
    expect(item.category.type, EntryType.income);
  });

  test('restores through the database function', () async {
    await repository.restore('t');
    expect(sent.url.path, endsWith('/rpc/restore_transaction'));
    expect(jsonDecode(sent.body), {'p_transaction_id': 't'});
    status = 400;
    body = {'code': 'MS009', 'message': 'raw'};
    await expectLater(
      repository.restore('t'),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.message,
          'message',
          contains('no longer be restored'),
        ),
      ),
    );
  });

  test('erases one or all', () async {
    await repository.erase('t');
    expect(sent.method, 'DELETE');
    expect(sent.url.path, endsWith('/deleted_transactions'));
    expect(sent.url.queryParameters, {'id': 'eq.t'});
    await repository.eraseAll();
    expect(sent.method, 'DELETE');
    expect(sent.url.queryParameters, {'id': 'not.is.null'});
  });
}
