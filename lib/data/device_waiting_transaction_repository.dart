import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../features/transactions/model/waiting_transaction.dart';
import 'transaction_json.dart';

/// Keeps them in secure storage, so they are encrypted. Unlike a saved copy,
/// this is the only place they are, so its problems are not hidden.
class DeviceWaitingTransactionRepository
    implements WaitingTransactionRepository {
  final FlutterSecureStorage _storage;
  const DeviceWaitingTransactionRepository(this._storage);

  static String _key(String owner) => 'waiting_transactions_$owner';

  @override
  Future<List<WaitingTransaction>> load(String owner) async {
    final text = await _storage.read(key: _key(owner));
    if (text == null) return const [];
    return [
      for (final row in (jsonDecode(text) as List).cast<Map<String, dynamic>>())
        WaitingTransaction(
          row['id'] as String,
          draftFromJson(row),
          problem: row['problem'] as String?,
          deleted: row['deleted'] as bool,
        ),
    ];
  }

  @override
  Future<void> save(String owner, List<WaitingTransaction> items) =>
      items.isEmpty
      ? _storage.delete(key: _key(owner))
      : _storage.write(
          key: _key(owner),
          value: jsonEncode([
            for (final item in items)
              {
                'id': item.id,
                ...draftToJson(item.draft),
                'problem': item.problem,
                'deleted': item.deleted,
              },
          ]),
        );
}
