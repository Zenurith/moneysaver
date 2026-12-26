import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_app.dart';

const _emptyTitles = {
  'Overview': 'Nothing to show yet',
  'Transactions': 'No transactions yet',
  'Budgets': 'No budgets yet',
  'Reports': 'No reports yet',
  'Settings': 'Currency',
};

void main() {
  for (final (name, size, nav) in [
    ('phone', const Size(360, 640), NavigationBar),
    ('desktop', const Size(1200, 800), ListTile),
  ]) {
    testWidgets('$name: every tab opens', (tester) async {
      await openTestApp(tester, size: size);
      expect(
        find.byType(NavigationBar),
        nav == NavigationBar ? findsOneWidget : findsNothing,
      );
      for (final MapEntry(key: tab, value: title) in _emptyTitles.entries) {
        await tester.tap(
          find.descendant(of: find.byType(nav), matching: find.text(tab)).first,
        );
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }
    });
  }

  testWidgets('sidebar rows are tall enough to tap', (tester) async {
    await openTestApp(tester, size: const Size(1200, 800));
    for (final tab in _emptyTitles.keys) {
      final row = find.widgetWithText(ListTile, tab).first;
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48), reason: tab);
    }
  });

  testWidgets('selected tab survives a resize', (tester) async {
    await openTestApp(tester);
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    expect(find.text('No budgets yet'), findsOneWidget);
    expect(find.text('Money Saver'), findsOneWidget);
  });
}
