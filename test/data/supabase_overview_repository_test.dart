import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_overview_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_transaction_repository.dart';

void main() {
  late Object body;
  late int status;
  late http.Request sent;
  late SupabaseClient client;
  late FakeTransactionRepository transactions;
  late SupabaseOverviewRepository repository;
  setUp(() {
    status = 200;
    transactions = FakeTransactionRepository();
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    repository = SupabaseOverviewRepository(client, transactions);
  });
  tearDown(() => client.dispose());

  test('combines database totals with the newest transactions', () async {
    body = [
      {'type': 'expense', 'category_id': 'food', 'total': 1550},
      {'type': 'income', 'category_id': 'salary', 'total': 300000000000},
    ];
    for (var i = 0; i < 7; i++) {
      transactions.put(testTransaction('$i'));
    }
    final summary = await repository.load(DateTime(2026, 12));
    expect(sent.url.path, '/rest/v1/rpc/monthly_totals');
    expect(jsonDecode(sent.body), {'month': '2026-12-01'});
    expect(summary.spending, 1550);
    expect(summary.income, 300000000000);
    expect(summary.recent, hasLength(5));
  });

  test('explains a missing database function', () async {
    status = 404;
    body = {'code': 'PGRST202', 'message': 'raw'};
    await expectLater(
      repository.load(DateTime(2026, 12)),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.message,
          'message',
          contains('needs an update'),
        ),
      ),
    );
  });
}
