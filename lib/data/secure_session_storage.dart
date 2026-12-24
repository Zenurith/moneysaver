import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the Supabase session in secure storage. The package's default is
/// shared preferences, which are not encrypted.
class SecureSessionStorage extends LocalStorage {
  static const _key = 'supabase_session';
  final FlutterSecureStorage _storage;
  const SecureSessionStorage(this._storage);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      // Unreadable, for example after restoring a device backup. Signing in
      // again is better than an app that cannot start.
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

/// Holds the short-lived code used by Supabase's PKCE sign-in flow.
class SecureCodeStorage extends GotrueAsyncStorage {
  final FlutterSecureStorage _storage;
  const SecureCodeStorage(this._storage);

  @override
  Future<String?> getItem({required String key}) => _storage.read(key: key);

  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> removeItem({required String key}) => _storage.delete(key: key);
}
