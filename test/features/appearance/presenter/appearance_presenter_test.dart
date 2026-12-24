import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/appearance/model/appearance_repository.dart';
import 'package:pratical/features/appearance/presenter/appearance_presenter.dart';

import '../../../support/fake_appearance_repository.dart';

void main() {
  late FakeAppearanceRepository repository;
  late AppearancePresenter presenter;
  setUp(() {
    repository = FakeAppearanceRepository();
    presenter = AppearancePresenter(repository);
  });
  tearDown(() => presenter.dispose());

  test('loads and remembers the choice', () async {
    repository.stored = Appearance.dark;
    await presenter.load();
    expect(presenter.state.appearance, Appearance.dark);
    await presenter.choose(Appearance.light);
    expect(repository.stored, Appearance.light);
  });

  test('follows the phone when the choice cannot be read', () async {
    repository.error = Exception('unreadable');
    await presenter.load();
    expect(presenter.state.appearance, Appearance.system);
    expect(presenter.state.error, isNull);
  });

  test('a failed save still changes the look and can be retried', () async {
    repository.error = Exception('full');
    await presenter.choose(Appearance.dark);
    expect(presenter.state.appearance, Appearance.dark);
    expect(presenter.state.error, isNotNull);
    repository.error = null;
    await presenter.choose(Appearance.dark);
    expect(presenter.state.error, isNull);
    expect(repository.stored, Appearance.dark);
  });
}
