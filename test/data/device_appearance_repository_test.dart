import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/device_appearance_repository.dart';
import 'package:pratical/features/appearance/model/appearance_repository.dart';

void main() {
  const repository = DeviceAppearanceRepository(FlutterSecureStorage());

  test('remembers the choice', () async {
    FlutterSecureStorage.setMockInitialValues({});
    expect(await repository.load(), Appearance.system);
    await repository.save(Appearance.dark);
    expect(await repository.load(), Appearance.dark);
  });

  test('follows the phone when the stored value is unknown', () async {
    FlutterSecureStorage.setMockInitialValues({'appearance': 'sepia'});
    expect(await repository.load(), Appearance.system);
  });
}
