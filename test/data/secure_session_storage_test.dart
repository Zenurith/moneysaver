import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/secure_session_storage.dart';

class _BrokenStorage extends Fake implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<String?>.error(PlatformException(code: 'unreadable'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saves, reads and removes the session', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storage = SecureSessionStorage(FlutterSecureStorage());
    expect(await storage.hasAccessToken(), isFalse);
    await storage.persistSession('session');
    expect(await storage.hasAccessToken(), isTrue);
    expect(await storage.accessToken(), 'session');
    await storage.removePersistedSession();
    expect(await storage.accessToken(), isNull);
  });

  test('an unreadable session counts as signed out', () async {
    final storage = SecureSessionStorage(_BrokenStorage());
    expect(await storage.hasAccessToken(), isFalse);
  });
}
