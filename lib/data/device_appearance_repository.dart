import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../features/appearance/model/appearance_repository.dart';

/// Keeps the choice with the other device settings, in secure storage.
class DeviceAppearanceRepository implements AppearanceRepository {
  static const _key = 'appearance';
  final FlutterSecureStorage _storage;
  const DeviceAppearanceRepository(this._storage);

  @override
  Future<Appearance> load() async =>
      Appearance.values.asNameMap()[await _storage.read(key: _key)] ??
      Appearance.system;

  @override
  Future<void> save(Appearance appearance) =>
      _storage.write(key: _key, value: appearance.name);
}
