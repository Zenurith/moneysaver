import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/features/appearance/model/appearance_repository.dart';

import '../support/fake_appearance_repository.dart';
import '../support/test_app.dart';

void main() {
  Brightness look(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

  testWidgets('follows the phone until something is chosen', (tester) async {
    final appearance = FakeAppearanceRepository();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openTestApp(tester, appearance: appearance);
    expect(look(tester), Brightness.dark);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Light'));
    expect(look(tester), Brightness.light);
    expect(appearance.stored, Appearance.light);
    await tapOn(tester, find.text('Dark'));
    expect(look(tester), Brightness.dark);
  });
}
