import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_budget_repository.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Map<String, Object?> replies;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseBudgetRepository repository;
  setUp(() {
    replies = {};
    status = 200;
    sent = [];
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent.add(request);
        final path = request.url.pathSegments.last;
        final body = replies['${request.method} $path'];
        return http.Response(
          body == null ? '' : jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    repository = SupabaseBudgetRepository(client);
  });
  tearDown(() => client.dispose());

  const row = {'category_id': 'food', 'limit_amount': 5, 'alert_threshold': 70};
  final draft = BudgetDraft(
    month: DateTime(2026, 12),
    categoryId: null,
    limit: 50000,
    alertThreshold: 80,
  );

  test('loads budgets with spending for the month', () async {
    replies = {
      'GET budgets': [
        {'id': 'b1', ...row},
      ],
      'POST monthly_totals': [
        {'type': 'expense', 'category_id': 'food', 'total': 4},
      ],
    };
    final progress = (await repository.load(DateTime(2026, 12))).single;
    expect(progress.budget.limit, 5);
    expect(progress.budget.alertThreshold, 70);
    expect(progress.spent, 4);
    final query = sent.firstWhere((r) => r.method == 'GET').url;
    expect(query.queryParameters['period'], 'eq.2026-12');
  });

  test('adding is a repeatable upsert without an owner', () async {
    await repository.add('b1', draft);
    expect(
      sent.single.headers['Prefer'],
      contains('resolution=merge-duplicates'),
    );
    expect(jsonDecode(sent.single.body), {
      'id': 'b1',
      'period': '2026-12',
      'category_id': null,
      'limit_amount': 50000,
      'alert_threshold': 80,
    });
  });

  test('updating changes only the limit and warning level', () async {
    replies = {
      'PATCH budgets': {'id': 'b1'},
    };
    await repository.update('b1', draft);
    expect(sent.single.url.queryParameters['id'], 'eq.b1');
    expect(jsonDecode(sent.single.body), {
      'limit_amount': 50000,
      'alert_threshold': 80,
    });
  });

  test('copies to the new month without touching existing budgets', () async {
    replies = {
      'GET budgets': [row],
    };
    final count = await repository.copy(
      from: DateTime(2026, 12),
      to: DateTime(2027),
    );
    expect(count, 1);
    expect(sent.first.url.queryParameters['period'], 'eq.2026-12');
    expect(sent.last.headers['Prefer'], contains('ignore-duplicates'));
    expect(
      sent.last.url.queryParameters['on_conflict'],
      'user_id,period,category_id',
    );
    expect(jsonDecode(sent.last.body), [
      {...row, 'period': '2027-01'},
    ]);
  });

  test('an empty month copies nothing', () async {
    replies = {'GET budgets': <Object>[]};
    expect(
      await repository.copy(from: DateTime(2026, 11), to: DateTime(2026, 12)),
      0,
    );
    expect(sent, hasLength(1));
  });

  test('explains a duplicate budget', () async {
    status = 409;
    replies = {
      'POST budgets': {'code': '23505', 'message': 'raw'},
    };
    await expectLater(
      repository.add('b1', draft),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.message,
          'message',
          contains('already have a budget'),
        ),
      ),
    );
  });
}
