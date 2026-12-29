import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/data/supabase_wish_chat_repository.dart';
import 'package:pratical/features/advice/model/wish_chat.dart';
import 'package:pratical/features/wishlist/model/month_money.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('sends only what the user agreed to, and explains problems', () async {
    late http.Request sent;
    var status = 200;
    final client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          jsonEncode({'advice': 'What for?'}),
          status,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    Future<String> send() => SupabaseWishChatRepository(client).send(
      const WishChatItem(
        name: 'Chair',
        kind: WishKind.need,
        daysWaited: 3,
        waitDays: 7,
        verdict: WishVerdict.fits,
        share: 34,
      ),
      ['Hi'],
    );
    expect(await send(), 'What for?');
    expect(sent.url.path, '/functions/v1/wishlist-chat');
    expect(jsonDecode(sent.body), {
      'item': {
        'name': 'Chair',
        'kind': 'need',
        'waited': 3,
        'wait': 7,
        'verdict': 'fits',
        'share': 34,
      },
      'messages': ['Hi'],
    });
    for (final (code, message) in [
      (429, 'tomorrow'),
      (503, 'The chat is not available'),
    ]) {
      status = code;
      await expectLater(
        send(),
        throwsA(predicate((Object error) => '$error'.contains(message))),
      );
    }
  });
}
