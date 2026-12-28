import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_debt_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBillRepository bills;
  late FakeDebtRepository debts;
  setUp(() {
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
    await tapOn(tester, find.text('No bill'));
    await tapOn(tester, find.text('Car loan').last);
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
    expect(find.text('Paid Thu, 24 Dec 2026'), findsOneWidget);
    expect(find.text('Ends February 2027'), findsOneWidget);

    await tapOn(tester, find.widgetWithText(ListTile, 'Car loan').last);
    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    await back(tester);
    expect(find.text('No payments yet.'), findsOneWidget);
    expect(find.text('RM 1,500.00'), findsOneWidget);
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
    expect(find.text('With extra'), findsNothing);
    await enter(tester, 'extra payment', '200');
    expect(find.textContaining('Within what your month'), findsOneWidget);
    expect(find.text('With extra'), findsNWidgets(2));
    expect(find.textContaining('months sooner, with RM'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Ends .* with extra')),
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
    expect(find.text('With extra'), findsNothing);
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
  });
}
