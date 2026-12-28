import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_wishlist_repository.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late Object? reply;
  late int status;
  late List<http.Request> sent;
  late SupabaseClient client;
  late SupabaseWishlistRepository repository;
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
    repository = SupabaseWishlistRepository(client);
  });
  tearDown(() => client.dispose());

  const draft = WishDraft(
    name: 'Chair',
    price: 9000,
    reason: 'Sore back',
    kind: WishKind.need,
    waitDays: 7,
    mood: WishMood.bored,
  );
  const row = {
    'name': 'Chair',
    'price': 9000,
    'reason': 'Sore back',
    'kind': 'need',
    'wait_days': 7,
    'mood': 'bored',
  };
  final day = DateTime(2026, 12, 24);
  Future<void> buy() => repository.buy(
    't1',
    'w1',
    categoryId: 'c1',
    amount: 8000,
    boughtOn: day,
    moneyAccountId: 'm1',
    deleteGoal: false,
  );
  Matcher fails(String text) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(text)),
  );

  test('reads items', () async {
    reply = [
      {'id': 'w1', ...row, 'added_on': '2026-12-24', 'status': 'skipped'},
      {
        'id': 'w2',
        ...row,
        'mood': null,
        'added_on': '2026-12-01',
        'status': 'bought',
        'bought_on': '2026-12-10',
        'worth': 'unsure',
        'transactions': {'amount': 8000},
      },
    ];
    final [wish, bought] = await repository.load();
    expect(sent.single.url.queryParameters['select'], contains('bought_on'));
    expect(bought.boughtOn, DateTime(2026, 12, 10));
    expect((bought.mood, bought.worth), (null, WishWorth.unsure));
    expect(bought.paid, 8000);
    expect((wish.mood, wish.worth), (WishMood.bored, null));
    expect((wish.paid, wish.boughtOn), (null, null));
    expect(wish.reason, 'Sore back');
    expect(wish.kind, WishKind.need);
    expect(wish.status, WishStatus.skipped);
    expect(wish.readyOn, DateTime(2026, 12, 31));
  });

  test('adds with the day, and edits only undecided items', () async {
    reply = {'id': 'w1'};
    await repository.add('w1', draft, addedOn: day);
    await repository.update('w1', draft);
    expect(
      sent.first.headers['Prefer'],
      contains('resolution=merge-duplicates'),
    );
    expect(jsonDecode(sent.first.body), {
      'id': 'w1',
      ...row,
      'added_on': '2026-12-24',
    });
    expect(jsonDecode(sent.last.body), row);
    expect(sent.last.url.queryParameters['id'], 'eq.w1');
    expect(sent.last.url.queryParameters['status'], 'eq.waiting');
  });

  test('skips through the database function', () async {
    await repository.skip('w1', deleteGoal: true);
    expect(sent.single.url.path, endsWith('/rpc/skip_wishlist_item'));
    expect(jsonDecode(sent.single.body), {
      'p_item_id': 'w1',
      'p_delete_goal': true,
    });
  });

  test('reviews only what was bought', () async {
    reply = {'id': 'w1'};
    await repository.review('w1', WishWorth.no);
    expect(jsonDecode(sent.single.body), {'worth': 'no'});
    expect(sent.single.url.queryParameters['id'], 'eq.w1');
    expect(sent.single.url.queryParameters['status'], 'eq.bought');
    status = 406;
    reply = {'code': 'PGRST116', 'message': 'raw'};
    await expectLater(
      repository.review('w1', WishWorth.no),
      fails('no longer exists'),
    );
  });

  test('buys through the database function', () async {
    await buy();
    expect(sent.single.url.path, endsWith('/rpc/buy_wishlist_item'));
    expect(jsonDecode(sent.single.body), {
      'p_transaction_id': 't1',
      'p_item_id': 'w1',
      'p_category_id': 'c1',
      'p_amount': 8000,
      'p_bought_on': '2026-12-24',
      'p_money_account_id': 'm1',
      'p_delete_goal': false,
    });
  });

  test('explains refused changes', () async {
    status = 400;
    reply = {'code': 'MS003', 'message': 'raw'};
    await expectLater(buy(), fails('already bought'));
    reply = {'code': '23503', 'message': 'raw'};
    await expectLater(buy(), fails('category'));
    status = 406;
    reply = {'code': 'PGRST116', 'message': 'raw'};
    await expectLater(repository.update('w1', draft), fails('already bought'));
  });
}
