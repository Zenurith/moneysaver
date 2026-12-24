import 'package:flutter_test/flutter_test.dart';

import '../support/fake_file_sharer.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('exports everything or one month', (tester) async {
    final sharer = FakeFileSharer();
    await openTestApp(
      tester,
      transactions: FakeTransactionRepository()..put(testTransaction('t')),
      sharer: sharer,
    );
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Export transactions'));
    expect(find.textContaining('not locked'), findsOneWidget);
    await tapOn(tester, find.text('Export'));
    await tapOn(tester, find.text('One month'));
    await tapOn(tester, find.text('Export'));
    expect(sharer.files.keys, [
      'money-saver-all-2026-12-24.csv',
      'money-saver-2026-12.csv',
    ]);
    await tapOn(tester, find.byTooltip('Previous month'));
    await tapOn(tester, find.text('Export'));
    expect(
      find.text('There are no transactions in November 2026.'),
      findsOneWidget,
    );
  });
}
