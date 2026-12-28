import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_import_repository.dart';
import 'package:pratical/features/csv_import/model/import_repository.dart';
import 'package:pratical/models/finance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? reply;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseImportRepository repository;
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
    repository = SupabaseImportRepository(client);
  });
  tearDown(() => client.dispose());

  final item = ImportItem(
    type: EntryType.expense,
    amount: 500,
    date: DateTime(2026, 12),
    note: 'Kopi',
    newCategory: 'Drinks',
    moneyAccountId: 'cash',
  );

  test('saves everything in one call', () async {
    await repository.save('i', 'x' * 300, [item]);
    expect(sent.single.url.path, endsWith('/rpc/import_transactions'));
    final body = jsonDecode(sent.single.body) as Map;
    expect((body['p_import_id'], body['p_file_name']), ('i', 'x' * 200));
    expect(body['p_rows'], [
      {
        'type': 'expense',
        'category_id': null,
        'category_name': 'Drinks',
        'amount': 500,
        'date': '2026-12-01',
        'note': 'Kopi',
        'money_account_id': 'cash',
      },
    ]);
  });

  test('explains a category that is gone', () async {
    status = 409;
    reply = {'code': '23503', 'message': 'x'};
    await expectLater(
      repository.save('i', 'f.csv', [item]),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.message,
          'message',
          contains('no longer available'),
        ),
      ),
    );
  });

  test('reads past imports, and undoes one', () async {
    reply = [
      {
        'id': 'i',
        'file_name': 'f.csv',
        'created_at': '2026-12-24T01:02:03+00:00',
        'transactions': [
          {'count': 3},
        ],
      },
    ];
    final past = (await repository.load()).single;
    expect((past.fileName, past.count), ('f.csv', 3));
    expect(past.importedAt.toUtc(), DateTime.utc(2026, 12, 24, 1, 2, 3));
    await repository.undo('i');
    expect(sent.last.method, 'DELETE');
    expect(sent.last.url.query, 'id=eq.i');
  });
}
