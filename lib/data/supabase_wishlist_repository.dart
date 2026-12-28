import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/wishlist/model/wish.dart';
import '../features/wishlist/model/wishlist_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseWishlistRepository implements WishlistRepository {
  static const _decided =
      'This item was already bought, skipped or deleted. Refresh and check it.';
  static const _messages = {
    '23503':
        'This category or account is no longer available. '
        'Choose another one.',
    // No row matched the change.
    'PGRST116': _decided,
    // Raised by the database function.
    'MS003': _decided,
  };
  final SupabaseClient _client;
  const SupabaseWishlistRepository(this._client);

  SupabaseQueryBuilder get _items => _client.from('wishlist_items');

  @override
  Future<List<Wish>> load() => guardSupabase(
    () async =>
        (await _items
                .select(
                  'id, name, price, reason, kind, added_on, wait_days, status, '
                  'mood, bought_on, worth, transactions(amount)',
                )
                .order('created_at', ascending: true))
            .map(_wish)
            .toList(),
  );

  @override
  Future<void> add(String id, WishDraft draft, {required DateTime addedOn}) =>
      guardSupabase(
        () async => await _items.upsert({
          'id': id,
          ..._row(draft),
          'added_on': dateOf(addedOn),
        }),
        messages: _messages,
      );

  // Selecting the row makes a change that matches nothing fail.
  @override
  Future<void> update(String id, WishDraft draft) => guardSupabase(
    () async => await _items
        .update(_row(draft))
        .eq('id', id)
        .eq('status', WishStatus.waiting.name)
        .select('id')
        .single(),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) =>
      guardSupabase(() async => await _items.delete().eq('id', id));

  @override
  Future<void> skip(String id) => guardSupabase(
    () async => await _items
        .update({'status': WishStatus.skipped.name})
        .eq('id', id)
        // Also matches a skipped item, so a retry works.
        .neq('status', WishStatus.bought.name)
        .select('id')
        .single(),
    messages: _messages,
  );

  @override
  Future<void> review(String id, WishWorth worth) => guardSupabase(
    () async => await _items
        .update({'worth': worth.name})
        .eq('id', id)
        .eq('status', WishStatus.bought.name)
        .select('id')
        .single(),
    messages: const {
      'PGRST116': 'This item no longer exists. Refresh and check it.',
    },
  );

  @override
  Future<void> buy(
    String transactionId,
    String id, {
    required String categoryId,
    required int amount,
    required DateTime boughtOn,
    String? moneyAccountId,
  }) => guardSupabase(
    () async => await _client.rpc<void>(
      'buy_wishlist_item',
      params: {
        'p_transaction_id': transactionId,
        'p_item_id': id,
        'p_category_id': categoryId,
        'p_amount': amount,
        'p_bought_on': dateOf(boughtOn),
        'p_money_account_id': moneyAccountId,
      },
    ),
    messages: _messages,
  );

  static Map<String, Object?> _row(WishDraft draft) => {
    'name': draft.name,
    'price': draft.price,
    'reason': draft.reason,
    'kind': draft.kind.name,
    'wait_days': draft.waitDays,
    'mood': draft.mood?.name,
  };

  static Wish _wish(Map<String, dynamic> row) => Wish(
    id: row['id'] as String,
    name: row['name'] as String,
    price: row['price'] as int,
    reason: row['reason'] as String,
    kind: WishKind.values.byName(row['kind'] as String),
    addedOn: DateTime.parse(row['added_on'] as String),
    waitDays: row['wait_days'] as int,
    status: WishStatus.values.byName(row['status'] as String),
    mood: WishMood.values.asNameMap()[row['mood']],
    boughtOn: switch (row['bought_on']) {
      final String day => DateTime.parse(day),
      _ => null,
    },
    // Null when its transaction was deleted.
    paid: (row['transactions'] as Map<String, dynamic>?)?['amount'] as int?,
    worth: WishWorth.values.asNameMap()[row['worth']],
  );
}
