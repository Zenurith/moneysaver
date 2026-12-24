import 'package:pratical/features/appearance/model/appearance_repository.dart';

class FakeAppearanceRepository implements AppearanceRepository {
  Appearance stored = Appearance.system;
  Object? error;

  @override
  Future<Appearance> load() async {
    if (error != null) throw error!;
    return stored;
  }

  @override
  Future<void> save(Appearance appearance) async {
    if (error != null) throw error!;
    stored = appearance;
  }
}
