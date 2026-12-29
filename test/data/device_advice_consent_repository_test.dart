import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/device_advice_consent_repository.dart';

void main() {
  test('remembers the agreement of one account only', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const repository = DeviceAdviceConsentRepository(FlutterSecureStorage());
    expect(await repository.hasAgreed('a'), isFalse);
    await repository.agree('a');
    expect(await repository.hasAgreed('a'), isTrue);
    expect(await repository.hasAgreed('b'), isFalse);
    const chat = DeviceAdviceConsentRepository.forChat(FlutterSecureStorage());
    expect(await chat.hasAgreed('a'), isFalse, reason: 'it sends more');
  });
}
