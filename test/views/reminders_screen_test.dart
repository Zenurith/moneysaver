import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_reminder_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeReminderRepository reminders;
  late FakeBillRepository bills;
  setUp(() {
    reminders = FakeReminderRepository();
    bills = FakeBillRepository(FakeTransactionRepository())..put('Rent');
  });

  Future<void> start(WidgetTester tester) => openTestApp(
    tester,
    size: const Size(360, 1000),
    bills: bills,
    reminders: reminders,
  );
  Future<void> openSettings(WidgetTester tester) async {
    await start(tester);
    await tapOn(tester, find.text('Settings'));
  }

  testWidgets('turns reminders on for the bills', (tester) async {
    await openSettings(tester);
    expect(find.text('Off'), findsOneWidget);
    await tapOn(tester, find.text('Bill reminders'));
    await tapOn(tester, find.text('Remind me about bills'));
    expect(reminders.titles, [
      'Rent is due tomorrow',
      'Rent is due today',
      'Rent is overdue',
    ]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('On, 9:00 AM'), findsOneWidget);

    await tapOn(tester, find.text('Sign out'));
    expect(reminders.titles, isEmpty);
  });

  testWidgets('explains when notifications are blocked', (tester) async {
    reminders.permission = false;
    await openSettings(tester);
    await tapOn(tester, find.text('Bill reminders'));
    await tapOn(tester, find.text('Remind me about bills'));
    expect(find.textContaining('Notifications are blocked'), findsOneWidget);
  });

  testWidgets('is hidden where it cannot work', (tester) async {
    reminders.supported = false;
    await openSettings(tester);
    expect(find.text('Bill reminders'), findsNothing);
  });

  testWidgets('returning to the app loads bills changed elsewhere', (
    tester,
  ) async {
    await start(tester);
    bills.put('Phone', due: DateTime(2026, 12, 20));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('1 overdue'), findsOneWidget);
  });
}
