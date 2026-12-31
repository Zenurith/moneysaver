import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/model/saved_copy.dart';
import '../features/auth/model/account.dart';
import '../features/categories/model/category.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import 'transaction_json.dart';

/// Keeps a copy in secure storage, so it is encrypted.
class DeviceSavedCopy<T> implements SavedCopy<T> {
  final FlutterSecureStorage _storage;
  final String _key;
  final Object? Function(T value) _encode;
  final T Function(dynamic json) _decode;

  /// One at a time, so a copy written late never outlives [clear].
  Future<void> _last = Future.value();
  DeviceSavedCopy(this._storage, this._key, this._encode, this._decode);

  @override
  Future<T?> read(String owner) async {
    try {
      final text = await _storage.read(key: _key);
      if (text == null) return null;
      final json = jsonDecode(text) as Map<String, dynamic>;
      return json['owner'] == owner ? _decode(json['value']) : null;
    } catch (_) {
      // Unreadable, or written by another version of the app.
      return null;
    }
  }

  @override
  Future<void> write(String owner, T value) => _next(
    () => _storage.write(
      key: _key,
      value: jsonEncode({'owner': owner, 'value': _encode(value)}),
    ),
  );

  @override
  Future<void> clear() => _next(() => _storage.delete(key: _key));

  Future<void> _next(Future<void> Function() action) =>
      _last = _last.then((_) => action()).catchError((_) {});
}

DeviceSavedCopy<Account> savedAccountCopy(FlutterSecureStorage storage) =>
    DeviceSavedCopy(
      storage,
      'copy_account',
      (account) => {
        'id': account.id,
        'name': account.name,
        'email': account.email,
        'currency': account.currency,
      },
      (json) => Account(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        currency: json['currency'] as String,
      ),
    );

DeviceSavedCopy<List<Category>> savedCategoriesCopy(
  FlutterSecureStorage storage,
) => DeviceSavedCopy(
  storage,
  'copy_categories',
  (categories) => [
    for (final category in categories)
      {
        'id': category.id,
        'name': category.name,
        'type': category.type.name,
        'icon': category.icon,
        'color': category.color,
      },
  ],
  (json) => [
    for (final row in json as List)
      Category(
        id: row['id'] as String,
        name: row['name'] as String,
        type: EntryType.values.byName(row['type'] as String),
        icon: row['icon'] as String,
        color: row['color'] as String,
      ),
  ],
);

DeviceSavedCopy<List<MoneyAccount>> savedMoneyAccountsCopy(
  FlutterSecureStorage storage,
) => DeviceSavedCopy(
  storage,
  'copy_money_accounts',
  (accounts) => [
    for (final account in accounts)
      {
        'id': account.id,
        'name': account.name,
        'kind': account.kind.name,
        'opening': account.opening,
        'balance': account.balance,
      },
  ],
  (json) => [
    for (final row in json as List)
      MoneyAccount(
        id: row['id'] as String,
        name: row['name'] as String,
        kind: MoneyAccountKind.values.byName(row['kind'] as String),
        opening: row['opening'] as int,
        balance: row['balance'] as int,
      ),
  ],
);

DeviceSavedCopy<List<Transaction>> savedRecentTransactionsCopy(
  FlutterSecureStorage storage,
) => DeviceSavedCopy(
  storage,
  'copy_recent_transactions',
  (transactions) => [
    for (final item in transactions)
      {
        'id': item.id,
        ...draftToJson(
          TransactionDraft(
            type: item.type,
            categoryId: item.categoryId,
            amount: item.amount,
            date: item.date,
            note: item.note,
            moneyAccountId: item.moneyAccountId,
          ),
        ),
      },
  ],
  (json) => [
    for (final row in json as List)
      draftFromJson(row as Map<String, dynamic>).withId(row['id'] as String),
  ],
);
