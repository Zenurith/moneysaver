import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/models/finance.dart';
import 'package:pratical/views/debt_paid_off.dart';
import 'package:pratical/views/home_screen.dart';
import 'package:pratical/widgets/debt_progress_bar.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_debt_repository.dart';
import '../support/fake_reminder_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBillRepository bills;
  late FakeDebtRepository debts;
  late FakeReminderRepository reminders;
  setUp(() {
    reminders = FakeReminderRepository();
    transactions = FakeTransactionRepository();
    bills = FakeBillRepository(transactions);
    debts = FakeDebtRepository(bills);
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1400),
  }) => openTestApp(
    tester,
    size: size,
    reminders: reminders,
    transactions: transactions,
    bills: bills,
    debts: debts,
  );
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1400),
  }) async {
    await start(tester, size: size);
    await tapOn(tester, find.text('Debts'));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey(key));
  Future<void> enter(WidgetTester tester, String key, String text) async {
    await tester.enterText(field(key), text);
    await tester.pumpAndSettle();
  }

  /// A full month with income, which leaves RM 300.00.
  void recordNovember() => transactions
    ..put(testTransaction('food', amount: 70000, date: DateTime(2026, 11, 5)))
    ..put(
      testTransaction(
        'salary',
        type: EntryType.income,
        amount: 100000,
        date: DateTime(2026, 11, 1),
      ),
    );

  testWidgets('a loan is paid through its bill, and undo restores it', (
    tester,
  ) async {
    bills.put('Car loan', amount: 50000);
    await open(tester);
    expect(find.text('No debts yet'), findsOneWidget);
    await tapOn(tester, find.text('Add debt'));
    expect(find.text('Save'), findsNothing, reason: 'the type comes first');
    await tapOn(tester, find.text('Loan'));
    await tapOn(tester, find.text('Use a bill I already have'));
    await tapOn(tester, find.textContaining('Car loan\n'));
    expect(field('debt payment'), findsNothing, reason: 'the bill sets it');
    expect(
      find.text('RM 500.00 a month, set by the bill Car loan.'),
      findsOneWidget,
    );
    expect(find.text('Remind me to pay this monthly'), findsNothing);
    await enter(tester, 'debt owed', '1500');
    await enter(tester, 'debt rate', '0');
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a rate above 0'), findsOneWidget);
    await tapOn(tester, find.text('Already included'));
    expect(field('debt rate'), findsNothing);
    await tapOn(tester, find.text('Save'));
    expect(find.text('March 2027'), findsOneWidget);
    expect(find.text('RM 1,500.00 owed in total'), findsOneWidget);

    await tapOn(tester, find.text('Car loan'));
    expect(find.text('No payments yet.'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(ListTile, 'Car loan').last);
    await tapOn(tester, find.text('Mark as paid'));
    await tapOn(tester, find.text('Confirm payment'));
    await back(tester);
    expect(find.text('RM 1,000.00'), findsOneWidget);
    expect(find.text('Bill · Paid Thu, 24 Dec 2026'), findsOneWidget);
    expect(find.text('Ends February 2027'), findsOneWidget);

    await tapOn(tester, find.widgetWithText(ListTile, 'Car loan').last);
    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    await back(tester);
    expect(find.text('No payments yet.'), findsOneWidget);
    expect(find.text('RM 1,500.00'), findsOneWidget);
  });

  testWidgets('records an extra payment without a bill, and undoes it', (
    tester,
  ) async {
    debts.put('Ali', owed: 5000, payment: null, kind: DebtKind.person);
    await open(tester);
    await tapOn(tester, find.text('Ali'));
    await tapOn(tester, find.text('Record payment'));
    expect(find.text('This month’s bill'), findsNothing);
    await enter(tester, 'paid amount', '20');
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('Choose a category'), findsOneWidget);
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Yesterday'));
    expect(find.textContaining('already part of it'), findsOneWidget);
    await tapOn(tester, find.text('Confirm payment'));
    expect(debts.changes, isEmpty, reason: 'the button is off');
    await tapOn(tester, find.text('Today'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 30.00'), findsOneWidget);
    expect(find.text('Extra · Paid Thu, 24 Dec 2026'), findsOneWidget);
    expect(transactions.stored.values.single.note, 'Ali');

    // The category is remembered, and too much still ends the debt.
    await tapOn(tester, find.text('Record payment'));
    await enter(tester, 'paid amount', '31');
    expect(find.textContaining('more than the RM 30.00 left'), findsOneWidget);
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('cleared for Ali'), findsOneWidget);
    await tapOn(tester, find.text('Done'));
    expect(transactions.stored.values.last.categoryId, 'food');
    expect(find.text('Paid off'), findsOneWidget);
    expect(find.text('Record payment'), findsNothing);
    expect(find.text('Update balance'), findsOneWidget);

    await tapOn(tester, find.text('Undo').last);
    expect(find.textContaining('goes up again'), findsOneWidget);
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('RM 19.00'), findsOneWidget);
    expect(transactions.stored, hasLength(1));
  });

  testWidgets('pays the bill when it is due, or an extra on top', (
    tester,
  ) async {
    bills.put('Card bill', amount: 5000);
    debts.put('Card', billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.text('Record payment'));
    String amount() =>
        tester.widget<TextFormField>(field('paid amount')).controller!.text;
    expect(amount(), '50.00');
    await tapOn(tester, find.text('Extra payment'));
    expect(amount(), '');
    await tapOn(tester, find.text('This month’s bill'));
    expect(amount(), '50.00');
    expect(find.textContaining('Marks Card bill, due Mon'), findsOneWidget);
    await tapOn(tester, find.text('Confirm payment'));
    expect(bills.bills['Card bill']!.dueDate, DateTime(2027, 1, 28));
    expect(find.text('RM 950.00'), findsOneWidget);

    // Next month's bill is far away, so an extra is suggested.
    await tapOn(tester, find.text('Record payment'));
    expect(amount(), '');
    expect(find.textContaining('On top of Card bill'), findsOneWidget);
    await enter(tester, 'paid amount', '10');
    await tapOn(tester, find.text('Confirm payment'));
    expect(transactions.stored.values.last.categoryId, 'bills');
    expect(find.text('RM 940.00'), findsOneWidget);
    expect(bills.bills['Card bill']!.dueDate, DateTime(2027, 1, 28));

    // The payment of the bill is undone here too, and makes it due again.
    await tapOn(tester, find.text('Undo').last);
    expect(find.textContaining('Its bill is due again'), findsOneWidget);
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('RM 990.00'), findsOneWidget);
    expect(find.textContaining('Due Mon, 28 Dec 2026'), findsOneWidget);
  });

  testWidgets('a bill paid before the balance leaves the debt alone', (
    tester,
  ) async {
    bills.put('Card bill', amount: 5000);
    debts.put('Card', billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.text('Record payment'));
    await tapOn(tester, find.text('Yesterday'));
    expect(find.textContaining('what you owe stays the same'), findsOneWidget);
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 1,000.00'), findsOneWidget);
    expect(find.textContaining('so not taken off'), findsOneWidget);
    expect(bills.bills['Card bill']!.dueDate, DateTime(2027, 1, 28));
  });

  testWidgets('keeps payments from before a new balance, and without the '
      'bill', (tester) async {
    bills.put('Card bill', amount: 5000);
    debts.put('Card', billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.text('Record payment'));
    await tapOn(tester, find.text('Confirm payment'));
    await tapOn(tester, find.text('Update balance'));
    await enter(tester, 'debt balance', '800');
    await tapOn(tester, find.text('Save balance'));
    expect(find.text('No payments yet.'), findsOneWidget);
    expect(find.textContaining('Balance updated on Thu'), findsOneWidget);
    expect(find.text('RM 50.00'), findsNWidgets(1));
    bills.bills.clear();
    bills.payments.clear();
    await back(tester);
    await tapOn(tester, find.text('Card'));
    expect(find.text('Bill · Paid Thu, 24 Dec 2026'), findsOneWidget);
    await tapOn(tester, find.text('Undo'));
    expect(find.textContaining('stays the same, because'), findsOneWidget);
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('RM 800.00'), findsOneWidget);
    expect(find.textContaining('Balance updated on'), findsNothing);
  });

  bool reminding(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  testWidgets('a new debt adds its own monthly bill', (tester) async {
    bills.put('Rent', categoryId: 'food');
    await open(tester);
    await tapOn(tester, find.text('Add debt'));
    await tapOn(tester, find.text('Owed to a person'));
    expect(reminding(tester), isFalse);
    expect(find.text('Monthly payment (optional)'), findsOneWidget);
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    expect(find.text('Monthly payment'), findsOneWidget);
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    await enter(tester, 'debt name', 'Ali');
    await enter(tester, 'debt owed', '300');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Choose a due date'), findsOneWidget);
    expect(find.textContaining('Enter an amount above zero'), findsOneWidget);
    await enter(tester, 'debt payment', '100');

    // What was typed is still there after a look at the reminders.
    expect(find.textContaining('Bill reminders are off'), findsOneWidget);
    await tapOn(tester, find.text('Turn on reminders'));
    await back(tester);
    await tapOn(tester, find.text('Choose the next due date'));
    await tapOn(tester, find.text('OK'));
    expect(find.text('Due Thu, 24 Dec 2026'), findsOneWidget);
    await tapOn(tester, find.text('Save'));
    final bill = bills.bills.values.last;
    expect((bill.name, bill.amount), ('Ali', 10000));
    expect(bill.categoryId, 'food', reason: 'like the newest bill');

    // The new bill can be paid straight away.
    await tapOn(tester, find.text('Ali'));
    await tapOn(tester, find.text('Record payment'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 200.00'), findsOneWidget);
  });

  testWidgets('starts on for a loan, with the category called Bills', (
    tester,
  ) async {
    reminders.settings = const ReminderSettings(enabled: true);
    await open(tester);
    await tapOn(tester, find.text('Add debt'));
    await tapOn(tester, find.text('Buy now, pay later'));
    expect(reminding(tester), isTrue);
    expect(find.textContaining('Bill reminders are off'), findsNothing);
    expect(find.text('Use a bill I already have'), findsNothing);
    await enter(tester, 'debt name', 'Phone');
    await enter(tester, 'debt payment', '100');
    await enter(tester, 'debt count', '3');
    await tapOn(tester, find.text('Choose the next due date'));
    await tapOn(tester, find.text('OK'));
    await tapOn(tester, find.text('Save'));
    expect(bills.bills.values.single.categoryId, 'bills');
    expect(find.text('RM 300.00 owed in total'), findsOneWidget);
  });

  testWidgets('an existing debt gets a bill, which then sets its payment', (
    tester,
  ) async {
    debts.put('Card', payment: 10000);
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.byTooltip('Edit debt'));
    expect(reminding(tester), isFalse, reason: 'no bill by surprise');
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    await tapOn(tester, find.text('Choose the next due date'));
    await tapOn(tester, find.text('OK'));
    await tapOn(tester, find.text('Save'));
    expect(debts.changes, ['save with bill']);
    expect(find.textContaining('RM 100.00 a month'), findsOneWidget);

    // Changing the bill changes the debt.
    await tapOn(tester, find.byTooltip('Edit debt'));
    await tapOn(tester, find.text('Edit bill'));
    await enter(tester, 'bill amount', '250');
    await tapOn(tester, find.text('Save').last);
    expect(find.textContaining('RM 250.00 a month, set by'), findsOneWidget);

    // Without the bill, the last amount stays and can be changed.
    await tapOn(tester, find.text('Stop using this bill'));
    expect(reminding(tester), isFalse);
    expect(
      tester.widget<TextFormField>(field('debt payment')).controller!.text,
      '250.00',
    );
    await tapOn(tester, find.text('Save'));
    expect(debts.debts['Card']!.billId, isNull);
    expect(debts.debts['Card']!.monthlyPayment, 25000);
    expect(bills.bills, hasLength(1), reason: 'only unlinked');
  });

  testWidgets('a bill that is no longer monthly gives the payment back', (
    tester,
  ) async {
    bills.put('Yearly', amount: 90000, repeat: BillRepeat.yearly);
    debts.put('Card', payment: 10000, billId: 'Yearly');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.byTooltip('Edit debt'));
    expect(find.textContaining('not a monthly bill'), findsOneWidget);
    await enter(tester, 'debt payment', '120');
    await tapOn(tester, find.text('Save'));
    expect(debts.debts['Card']!.monthlyPayment, 12000);
    expect(debts.debts['Card']!.billId, 'Yearly');
  });

  testWidgets('asks whether the bill goes with the debt', (tester) async {
    for (final id in ['One', 'Two']) {
      bills.put('$id bill');
      debts.put(id, billId: '$id bill');
    }
    await open(tester);
    Future<void> delete(String id, String choice) async {
      await tapOn(tester, find.text(id));
      await tapOn(tester, find.byTooltip('Edit debt'));
      await tapOn(tester, find.text('Delete debt'));
      await tapOn(tester, find.text('Cancel'));
      await tapOn(tester, find.text('Delete debt'));
      await tapOn(tester, find.text(choice));
    }

    await delete('One', 'Only the debt');
    expect(bills.bills.keys, ['One bill', 'Two bill']);
    await delete('Two', 'The debt and its bill');
    expect(bills.bills.keys, ['One bill']);
    expect(find.text('No debts yet'), findsOneWidget);
  });

  testWidgets('each type asks only for what it needs', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add debt'));
    await tapOn(tester, find.text('Credit card'));
    expect(field('debt rate'), findsOneWidget);
    await tapOn(tester, find.text('Owed to a person'));
    expect(field('debt rate'), findsNothing);
    await tapOn(tester, find.text('Buy now, pay later'));
    expect(field('debt rate'), findsNothing);
    expect(field('debt owed'), findsNothing);
    await enter(tester, 'debt name', 'Phone');
    await enter(tester, 'debt payment', '100');
    await enter(tester, 'debt count', '3');
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 300.00 owed in total'), findsOneWidget);
    await back(tester);
    expect(
      find.text('RM 300.00 owed, debt-free in March 2027'),
      findsOneWidget,
    );
  });

  testWidgets('shows what paying extra changes', (tester) async {
    recordNovember();
    debts
      ..put('Card', rate: 1800)
      ..put('Car', owed: 20000, kind: DebtKind.loan);
    await open(tester);
    expect(
      find.text('Your month usually leaves about RM 300.00.'),
      findsOneWidget,
    );
    expect(find.text('With this'), findsNothing);
    await enter(tester, 'extra payment', '200');
    expect(find.textContaining('Within what your month'), findsOneWidget);
    expect(find.text('With this'), findsNWidgets(2));
    expect(find.textContaining('months sooner, with RM'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Ends .* if paid faster')),
      findsNWidgets(2),
    );
    expect(find.textContaining('highest interest rate'), findsOneWidget);

    await tapOn(tester, find.text('Card').first);
    await tapOn(tester, find.text('Car').last);
    expect(find.textContaining('may not save interest'), findsOneWidget);

    await enter(tester, 'extra payment', '300.01');
    expect(find.textContaining('More than your month'), findsOneWidget);
    await enter(tester, 'extra payment', 'x');
    expect(find.text('Enter an amount like 100'), findsOneWidget);
    expect(find.text('With this'), findsNothing);
  });

  testWidgets('shows what moving finished payments changes', (tester) async {
    debts
      ..put('Card', rate: 1800)
      ..put('Phone', owed: 20000, kind: DebtKind.loan);
    await open(tester);
    expect(find.text('With this'), findsNothing);
    final move = find.text('Move finished payments to the next debt');
    await tapOn(tester, move);
    expect(find.text('With this'), findsNWidgets(2));
    expect(find.textContaining('months sooner, with RM'), findsOneWidget);
    expect(
      find.textContaining('Payments of finished debts go here first'),
      findsOneWidget,
    );
    // It costs nothing on top, so it is not compared with a usual month.
    expect(find.textContaining('Within what your month'), findsNothing);

    await enter(tester, 'extra payment', '50');
    expect(
      find.textContaining('The extra and finished payments go here first'),
      findsOneWidget,
    );
    await enter(tester, 'extra payment', '');
    await tapOn(tester, move);
    expect(find.text('With this'), findsNothing);

    // It starts off again the next time.
    await tapOn(tester, move);
    await back(tester);
    await tapOn(tester, find.text('Debts'));
    expect(find.text('With this'), findsNothing);
  });

  testWidgets('a single debt has nowhere to move a payment', (tester) async {
    debts
      ..put('Card', rate: 1800)
      ..put('Ali', owed: 5000, payment: null, kind: DebtKind.person);
    await open(tester);
    expect(field('extra payment'), findsOneWidget);
    expect(find.textContaining('Move finished payments'), findsNothing);
  });

  testWidgets('says what a payment that is too low needs', (tester) async {
    debts.put('Card', rate: 1800, payment: 100);
    await open(tester);
    expect(find.text('Not yet in sight'), findsOneWidget);
    expect(
      find.textContaining('At RM 1.00 a month, Card never ends.'),
      findsOneWidget,
    );
    await enter(tester, 'extra payment', '100');
    expect(find.textContaining('every debt would end'), findsOneWidget);
  });

  testWidgets('money without a payment is left out of the date', (
    tester,
  ) async {
    debts.put('Ali', owed: 5000, payment: null, kind: DebtKind.person);
    await open(tester);
    expect(find.textContaining('Add a monthly payment'), findsOneWidget);
    expect(field('extra payment'), findsNothing);
    debts.put('Phone');
    await back(tester);
    await tapOn(tester, find.text('Debts'));
    expect(find.text('RM 1,050.00 owed in total'), findsOneWidget);
    expect(find.textContaining('Not counting debts without'), findsOneWidget);
    await back(tester);
    expect(find.text('RM 1,050.00 owed'), findsOneWidget);
  });

  testWidgets('updating the balance to zero pays it off', (tester) async {
    bills.put('Card bill');
    debts.put('Card', rate: 1800, billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    expect(find.textContaining('interest is added each month'), findsOneWidget);
    await tapOn(tester, find.text('Update balance'));
    debts.changeError = const AppFailure('No connection');
    await enter(tester, 'debt balance', '0');
    await tapOn(tester, find.text('Save balance'));
    expect(find.text('No connection'), findsOneWidget);
    debts.changeError = null;
    await tapOn(tester, find.text('Save balance'));
    expect(find.textContaining('Its bill Card bill is still'), findsOneWidget);
    await back(tester);
    expect(find.text('You are debt-free'), findsOneWidget);
    expect(find.text('Its bill Card bill is still active'), findsOneWidget);
  });

  testWidgets('says that a balance with interest is an estimate', (
    tester,
  ) async {
    debts
      ..put('Card', rate: 1800)
      ..put('Phone');
    debts.interest['Card'] = 1500;
    await start(tester);
    expect(find.textContaining('About RM 2,015.00 owed'), findsOneWidget);
    await tapOn(tester, find.text('Debts'));
    expect(find.text('About RM 2,015.00 owed in total'), findsOneWidget);
    expect(find.textContaining('About RM 1,015.00 left'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^RM 1,000.00 left')), findsOneWidget);
    await tapOn(tester, find.text('Card'));
    expect(find.text('About this much left'), findsOneWidget);
    expect(find.textContaining('Includes about RM 15.00'), findsOneWidget);
  });

  testWidgets('deleting the bill unlinks the debt', (tester) async {
    bills.put('Card bill');
    debts.put('Card', billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.text('Card bill'));
    await tapOn(tester, find.byTooltip('Edit bill'));
    await tapOn(tester, find.text('Delete bill'));
    await tapOn(tester, find.text('Delete'));
    expect(find.textContaining('No bill is linked'), findsOneWidget);
  });

  testWidgets('edits and deletes a debt', (tester) async {
    debts.put('Card', rate: 1800);
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.byTooltip('Edit debt'));
    expect(field('debt owed'), findsNothing);
    await enter(tester, 'debt name', 'Visa');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Visa'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Edit debt'));
    await tapOn(tester, find.text('Delete debt'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No debts yet'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    debts.loadError = const AppFailure('No connection');
    await open(tester);
    debts.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('No debts yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text and amounts', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    recordNovember();
    final long = 'A very long name for a loan ' * 2;
    debts
      ..put(long, owed: 100000000000, rate: 450)
      ..put('Card', owed: 100000000000, payment: 100000000000);
    await start(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Debts'));
    await tapOn(tester, find.text('Debts'));
    await scrollTo(tester, field('extra payment'));
    await enter(tester, 'extra payment', '1000000000');
    await scrollTo(tester, find.textContaining('This is an estimate'));
    expect(tester.takeException(), isNull);
    // Back up to the list.
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Card'),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tapOn(tester, find.widgetWithText(ListTile, 'Card'));
    await scrollTo(tester, find.text('Record payment'));
    await tapOn(tester, find.text('Record payment'));
    expect(tester.takeException(), isNull);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tapOn(tester, find.byTooltip('Edit debt'));
    await tapOn(tester, find.text('Remind me to pay this monthly'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows how far a debt has come', (tester) async {
    debts
      ..put('Car', owed: 100000)
      ..put('Card', owed: 50000, rate: 1800)
      ..put('Loan', owed: 100000, rate: 1200, kind: DebtKind.loan);
    // Two weeks later: new spending on the card, and interest on the loan.
    final later = DateTime(2027, 1, 7);
    await debts.setOwed('Card', 80000, today: later);
    debts.interest['Loan'] = 1000;
    await open(tester);
    // The card and the loan are higher than when they were added.
    expect(find.byType(DebtProgressBar), findsOneWidget);
    await tapOn(tester, find.text('Card'));
    expect(find.text('RM 300.00 more than when you added it'), findsOneWidget);
    expect(find.byType(DebtProgressBar), findsNothing);
    await back(tester);

    await tapOn(tester, find.text('Car'));
    await tapOn(tester, find.text('Record payment'));
    await enter(tester, 'paid amount', '250');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 250.00 of RM 1,000.00'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('25% cleared')), findsOneWidget);
    expect(find.textContaining('You have paid'), findsNothing);
    await back(tester);

    await tapOn(tester, find.text('Loan'));
    await tapOn(tester, find.text('Record payment'));
    await enter(tester, 'paid amount', '100');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 90.00 of RM 1,000.00'), findsOneWidget);
    expect(find.text('You have paid RM 100.00 since adding it'), findsOne);
  });

  testWidgets('the last bill payment celebrates and can end the bill', (
    tester,
  ) async {
    bills.put('Car bill', amount: 10000);
    debts.put('Car', owed: 10000, billId: 'Car bill');
    await start(tester);
    await tapOn(tester, find.text('Bills'));
    await tapOn(tester, find.text('Car bill'));
    await tapOn(tester, find.text('Mark as paid'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('Debt paid off'), findsOneWidget);
    expect(find.text('cleared for Car'), findsOneWidget);

    bills.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('End its bill'));
    expect(find.text('No connection'), findsOneWidget);
    bills.changeError = null;
    await tapOn(tester, find.text('End its bill'));
    expect(find.text('Debt paid off'), findsNothing);
    expect(find.textContaining('Ended. To start it again'), findsOneWidget);
    expect(find.text('Mark as paid'), findsNothing);

    // Undoing the bill's own payment starts it again.
    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('Mark as paid'), findsOneWidget);
    expect(bills.bills['Car bill']!.dueDate, DateTime(2026, 12, 28));
  });

  testWidgets('a bill can end later, and start again after an undo', (
    tester,
  ) async {
    bills.put('Car bill', due: DateTime(2027, 2, 1));
    debts.put('Car', owed: 10000, billId: 'Car bill');
    await open(tester);
    await tapOn(tester, find.text('Car'));
    await tapOn(tester, find.text('Record payment'));
    await enter(tester, 'paid amount', '100');
    await tapOn(tester, find.text('Confirm payment'));
    await tapOn(tester, find.text('Not now'));
    expect(find.byType(DebtProgressBar), findsNothing);
    await tapOn(tester, find.text('End its bill'));
    expect(bills.bills['Car bill']!.ended, isTrue);
    expect(find.text('Paid off'), findsOneWidget);

    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    expect(find.textContaining('This bill has ended'), findsOneWidget);
    await tapOn(tester, find.text('Choose a new due date'));
    await tapOn(tester, find.text('Choose the next due date'));
    await tapOn(tester, find.text('OK'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('This bill has ended'), findsNothing);
    expect(bills.bills['Car bill']!.dueDate, DateTime(2026, 12, 24));
  });

  testWidgets('an ended bill can be renamed without starting it', (
    tester,
  ) async {
    bills.put('Old loan');
    await bills.end('Old loan');
    await start(tester);
    await tapOn(tester, find.text('Bills'));
    expect(find.text('Ended'), findsOneWidget);
    await tapOn(tester, find.text('Old loan'));
    await tapOn(tester, find.byTooltip('Edit bill'));
    await enter(tester, 'bill name', 'Car 2020');
    await tapOn(tester, find.text('Save'));
    expect(bills.bills['Old loan']!.name, 'Car 2020');
    expect(bills.bills['Old loan']!.ended, isTrue);
  });

  testWidgets('a cleared card is quiet, but its bill can end', (tester) async {
    bills.put('Card bill', due: DateTime(2027, 2, 1));
    debts.put('Card', owed: 10000, rate: 1800, billId: 'Card bill');
    await open(tester);
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.text('Update balance'));
    await enter(tester, 'debt balance', '0');
    await tapOn(tester, find.text('Save balance'));
    expect(find.text('Debt paid off'), findsNothing);
    expect(find.text('End its bill'), findsOneWidget);
  });

  testWidgets('the celebration fits a small phone with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    bills.put('A bill with quite a long name', due: DateTime(2027, 2, 1));
    debts.put(
      'Car',
      owed: 100000000000,
      billId: 'A bill with quite a long name',
    );
    await start(tester, size: const Size(320, 568));
    final context = tester.element(find.byType(HomeScreen));
    final presenters = tester
        .widget<HomeScreen>(find.byType(HomeScreen))
        .presenters;
    unawaited(
      showDebtPaidOff(context, presenters, presenters.debts.state.debts!.first),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapOn(tester, find.text('Not now'));
    expect(find.text('Debt paid off'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a debt keeps a bill that is not in the list', (
    tester,
  ) async {
    bills.put('Phone');
    await open(tester);
    // Both are added on another device, and then only the debts load here.
    bills
      ..put('elsewhere', amount: 10000)
      ..loadError = const AppFailure('No luck');
    debts.put('Card', payment: 10000, billId: 'elsewhere');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Card'));
    await tapOn(tester, find.byTooltip('Edit debt'));
    expect(find.textContaining('not in your list right now'), findsOneWidget);
    expect(find.text('Remind me to pay this monthly'), findsNothing);
    await enter(tester, 'debt name', 'Visa');
    await tapOn(tester, find.text('Save'));
    expect(debts.debts['Card']!.name, 'Visa');
    expect(debts.debts['Card']!.billId, 'elsewhere');

    await tapOn(tester, find.byTooltip('Edit debt'));
    await tapOn(tester, find.text('Stop using this bill'));
    await tapOn(tester, find.text('Save'));
    expect(debts.debts['Card']!.billId, isNull);
  });

  testWidgets('a payment that fails keeps the form', (tester) async {
    debts
      ..put('Ali', kind: DebtKind.person)
      ..changeError = const AppFailure('No luck');
    await open(tester);
    await tapOn(tester, find.text('Ali'));
    await tapOn(tester, find.text('Record payment'));
    await enter(tester, 'paid amount', '12.34');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('No luck'), findsWidgets);
    expect(find.text('12.34'), findsOneWidget);
    expect(find.text('Confirm payment'), findsOneWidget);
  });
}
