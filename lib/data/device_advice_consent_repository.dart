import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../features/advice/model/advice_repository.dart';

/// Remembers the last account that agreed on this device. Another account is
/// asked for itself.
class DeviceAdviceConsentRepository implements AdviceConsentRepository {
  final FlutterSecureStorage _storage;
  final String _key;
  const DeviceAdviceConsentRepository(this._storage) : _key = 'advice_consent';
  const DeviceAdviceConsentRepository.forChat(this._storage)
    : _key = 'wish_chat_consent';

  @override
  Future<bool> hasAgreed(String accountId) async =>
      await _storage.read(key: _key) == accountId;

  @override
  Future<void> agree(String accountId) =>
      _storage.write(key: _key, value: accountId);
}
