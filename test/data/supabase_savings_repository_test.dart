import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_savings_repository.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? reply;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseSavingsRepository repository;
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
    repository = SupabaseSavingsRepository(client);
  });
  tearDown(() => client.dispose());

  final entry = SavingsEntryDraft(
    goalId: 'g1',
    type: SavingsType.withdrawal,
    amount: 500,
    date: DateTime(2026, 12, 24),
  );
  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('reads goals with and without a date', () async {
    reply = [
      {
        'id': 'g1',
        'name': 'Trip',
        'target_amount': 10000,
        'target_date': '2027-06-01',
        'saved_amount': 2500,
        'wishlist_item_id': 'w1',
      },
      {
        'id': 'g2',
        'name': 'Car',
        'target_amount': 1,
        'target_date': null,
        'saved_amount': 0,
      },
    ];
    final goals = await repository.loadGoals();
    expect(goals.first.saved, 2500);
    expect(goals.first.targetDate, DateTime(2027, 6));
    expect(goals.last.targetDate, isNull);
    expect(goals.first.wishId, 'w1');
    expect(goals.last.wishId, isNull);
  });

  test("reads one goal's latest entries", () async {
    reply = [
      {'id': 'e1', 'type': 'deposit', 'amount': 5, 'date': '2026-12-24'},
    ];
    final entries = await repository.loadEntries('g1');
    expect(entries.single.type, SavingsType.deposit);
    expect(entries.single.date, DateTime(2026, 12, 24));
    final query = sent.single.url.queryParameters;
    expect(query['goal_id'], 'eq.g1');
    expect(query['limit'], '100');
    expect(query['order'], startsWith('date.desc'));
  });

  test('adding is a repeatable upsert without an owner or total', () async {
    await repository.addGoal(
      'g1',
      SavingsGoalDraft(
        name: 'Trip',
        target: 10000,
        targetDate: DateTime(2027, 6),
      ),
    );
    await repository.addEntry('e1', entry);
    for (final request in sent) {
      expect(
        request.headers['Prefer'],
        contains('resolution=merge-duplicates'),
      );
    }
    expect(jsonDecode(sent.first.body), {
      'id': 'g1',
      'name': 'Trip',
      'target_amount': 10000,
      'target_date': '2027-06-01',
    });
    expect(jsonDecode(sent.last.body), {
      'id': 'e1',
      'goal_id': 'g1',
      'type': 'withdrawal',
      'amount': 500,
      'date': '2026-12-24',
    });
  });

  test('starts a goal for a wishlist item once', () async {
    await repository.addGoalForWish('w1', name: 'Bike', target: 9000);
    expect(
      sent.single.headers['Prefer'],
      contains('resolution=ignore-duplicates'),
    );
    expect(jsonDecode(sent.single.body), {
      'id': 'w1',
      'name': 'Bike',
      'target_amount': 9000,
      'wishlist_item_id': 'w1',
    });
    status = 400;
    reply = {'code': 'MS003', 'message': 'raw'};
    await expectLater(
      repository.addGoalForWish('w1', name: 'Bike', target: 9000),
      fails('already bought'),
    );
  });

  test('reads what was saved for wishlist items before a day', () async {
    reply = [
      {'wishlist_item_id': 'w1', 'saved': 400},
    ];
    final saved = await repository.savedForWishes(before: DateTime(2026, 12));
    expect(saved, {'w1': 400});
    expect(sent.single.url.path, endsWith('/rpc/wish_savings_before'));
    expect(jsonDecode(sent.single.body), {'p_day': '2026-12-01'});
  });

  test('explains when there is not enough saved', () async {
    status = 400;
    reply = {'code': '23514', 'message': 'raw'};
    await expectLater(
      repository.addEntry('e1', entry),
      fails('more than you have saved'),
    );
    await expectLater(repository.deleteEntry('e1'), fails('been taken out'));
  });

  test('explains when an edited goal is gone', () async {
    status = 406;
    reply = {'code': 'PGRST116', 'message': 'raw'};
    await expectLater(
      repository.updateGoal('g1', const SavingsGoalDraft(name: 'x', target: 1)),
      fails('no longer exists'),
    );
  });
}
