/// The names are stored on the device.
enum Appearance { system, light, dark }

abstract interface class AppearanceRepository {
  Future<Appearance> load();
  Future<void> save(Appearance appearance);
}
