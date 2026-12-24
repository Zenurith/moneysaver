import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_category_repository.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/models/finance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _row = {
  'id': 'c1',
  'name': 'Food',
  'type': 'expense',
  'icon': 'food',
  'color': '#D9824B',
};
const _draft = CategoryDraft(name: 'Food', type: EntryType.expense);

void main() {
  late Object? body;
  late int status;
  late http.Request sent;
  late SupabaseClient client;
  late SupabaseCategoryRepository repository;
  setUp(() {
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
    repository = SupabaseCategoryRepository(client);
  });
  tearDown(() => client.dispose());

  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('loads categories', () async {
    body = [_row];
    final category = (await repository.load()).single;
    expect(category.name, 'Food');
    expect(category.type, EntryType.expense);
  });

  test('adds with the type and leaves the owner to the database', () async {
    body = _row;
    await repository.add(_draft);
    expect(sent.method, 'POST');
    expect(jsonDecode(sent.body), {
      'name': 'Food',
      'icon': 'category',
      'color': '#4D8B70',
      'type': 'expense',
    });
  });

  test('updates one category without sending its type', () async {
    body = _row;
    await repository.update('c1', _draft);
    expect(sent.method, 'PATCH');
    expect(sent.url.queryParameters['id'], 'eq.c1');
    expect(jsonDecode(sent.body), isNot(contains('type')));
  });

  test('deletes only the chosen category', () async {
    body = null;
    status = 204;
    await repository.delete('c1');
    expect(sent.method, 'DELETE');
    expect(sent.url.queryParameters['id'], 'eq.c1');
  });

  test('explains database errors', () async {
    status = 409;
    body = {'code': '23503', 'message': 'raw'};
    await expectLater(repository.delete('c1'), fails('used by transactions'));
    body = {'code': '23505', 'message': 'raw'};
    await expectLater(repository.add(_draft), fails('already have'));
    status = 406;
    body = {'code': 'PGRST116', 'message': 'raw'};
    await expectLater(repository.update('c1', _draft), fails('no longer'));
  });
}
