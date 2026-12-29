import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/advice/model/wish_chat.dart';
import 'ask_edge_function.dart';

/// Talks through the `wishlist-chat` Edge Function.
class SupabaseWishChatRepository implements WishChatRepository {
  final SupabaseClient _client;
  const SupabaseWishChatRepository(this._client);

  @override
  Future<String> send(WishChatItem item, List<String> messages) =>
      askEdgeFunction(
        _client,
        'wishlist-chat',
        {
          'item': {
            'name': item.name,
            'kind': item.kind.name,
            'waited': item.daysWaited,
            'wait': item.waitDays,
            'verdict': item.verdict.name,
            'share': item.share,
          },
          'messages': messages,
        },
        unavailable:
            'The chat is not available right now. Please try again later.',
      );
}
