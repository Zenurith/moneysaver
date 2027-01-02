import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/reminders/model/reminder.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_budget_repository.dart';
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
    await tapOn(tester, find.text('Reminders'));
    await tapOn(tester, find.text('Bills and wishlist'));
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

  testWidgets('reviews cash weekly on a chosen day', (tester) async {
    await openSettings(tester);
    await tapOn(tester, find.text('Reminders'));
    expect(find.text('Review day'), findsNothing);
    await tapOn(tester, find.text('Cash review'));
    expect(find.text('Sunday'), findsOneWidget);
    await tapOn(tester, find.text('Review day'));
    await tapOn(tester, find.text('Friday'));
    expect(find.text('Friday'), findsOneWidget);
    expect(reminders.titles, ['Time to check your money']);
    expect(reminders.schedules.last.first.at, DateTime(2026, 12, 25, 9));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('On, 9:00 AM'), findsOneWidget);
  });

  testWidgets('alerts about a budget as soon as spending reaches it', (
    tester,
  ) async {
    final transactions = FakeTransactionRepository()
      ..put(testTransaction('t', amount: 7000));
    final budgets = FakeBudgetRepository(transactions)
      ..put('b', categoryId: 'food');
    await openTestApp(
      tester,
      size: const Size(360, 1000),
      transactions: transactions,
      budgets: budgets,
      reminders: reminders,
    );
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Reminders'));
    await tapOn(tester, find.text('Budgets').last);
    expect(reminders.alerts, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('On for budgets'), findsOneWidget);

    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('-RM 70.00'));
    await tester.enterText(find.byKey(const ValueKey('amount')), '85');
    await tapOn(tester, find.text('Save'));
    expect(reminders.alerts, ['You have reached 80% of your Food budget']);

    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Sign out'));
    expect(reminders.visibleAlerts, isEmpty);
  });

  testWidgets('explains when notifications are blocked', (tester) async {
    reminders.permission = false;
    await openSettings(tester);
    await tapOn(tester, find.text('Reminders'));
    await tapOn(tester, find.text('Bills and wishlist'));
    expect(find.textContaining('Notifications are blocked'), findsOneWidget);
  });

  testWidgets('is hidden where it cannot work', (tester) async {
    reminders.supported = false;
    await openSettings(tester);
    expect(find.text('Reminders'), findsNothing);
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

  testWidgets('offers to read the settings again', (tester) async {
    reminders
      ..settings = const ReminderSettings(enabled: true)
      ..settingsError = StateError('locked');
    await openSettings(tester);
    expect(find.text('Could not be read'), findsOneWidget);
    await tapOn(tester, find.text('Reminders'));
    expect(find.textContaining('could not be read'), findsOneWidget);
    reminders.settingsError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Bills and wishlist'), findsOneWidget);
  });
}
