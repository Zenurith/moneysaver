import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/bills/model/bill.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBillRepository bills;
  setUp(() {
    transactions = FakeTransactionRepository();
    bills = FakeBillRepository(transactions);
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1000),
  }) =>
      openTestApp(tester, size: size, transactions: transactions, bills: bills);
  Future<void> open(WidgetTester tester) async {
    await start(tester);
    await tapOn(tester, find.text('Bills'));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds a bill', (tester) async {
    await open(tester);
    expect(find.text('No bills yet'), findsOneWidget);
    await tapOn(tester, find.text('Add bill'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a name'), findsOneWidget);
    expect(find.text('Choose a category'), findsOneWidget);
    await tester.enterText(field('bill name'), 'Phone');
    await tester.enterText(field('bill amount'), '60');
    await tapOn(tester, find.text('Category').last);
    expect(find.text('Salary'), findsNothing, reason: 'expenses only');
    await tapOn(tester, find.text('Food').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('Choose a due date'), findsOneWidget);
    await tapOn(tester, find.text('Choose the next due date'));
    await tapOn(tester, find.text('OK'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Next 7 days'), findsOneWidget);
    expect(find.text('RM 60.00 · Thu, 24 Dec 2026'), findsOneWidget);
    expect(find.textContaining('about RM 60.00 a month'), findsOneWidget);
  });

  testWidgets('paying updates the Overview, and undo reverses it', (
    tester,
  ) async {
    bills.put('Rent', amount: 120000, due: DateTime(2026, 12, 20));
    await start(tester);
    expect(find.text('1 overdue, RM 1,200.00'), findsOneWidget);
    await tapOn(tester, find.text('Bills'));
    expect(find.text('Overdue'), findsOneWidget);
    await tapOn(tester, find.text('Rent'));
    expect(find.text('Overdue since Sun, 20 Dec 2026'), findsOneWidget);
    await tapOn(tester, find.text('Mark as paid'));
    await tester.enterText(field('paid amount'), '1250');
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('RM 1,250.00'), findsOneWidget);
    expect(find.text('Due Wed, 20 Jan 2027'), findsOneWidget);
    await back(tester);
    await back(tester);
    expect(find.text('Next: Rent, Wed, 20 Jan 2027'), findsOneWidget);
    expect(find.text('-RM 1,250.00'), findsOneWidget);

    await tapOn(tester, find.text('Bills').first);
    await tapOn(tester, find.text('Rent'));
    bills.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    bills.changeError = null;
    await tapOn(tester, find.text('Undo'));
    await tapOn(tester, find.text('Undo payment'));
    expect(find.text('No payments yet.'), findsOneWidget);
    await back(tester);
    await back(tester);
    expect(find.text('1 overdue, RM 1,200.00'), findsOneWidget);
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });

  testWidgets('a one-off bill moves to Paid', (tester) async {
    bills.put('Deposit', repeat: BillRepeat.none);
    await open(tester);
    await tapOn(tester, find.text('Deposit'));
    await tapOn(tester, find.text('Mark as paid'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Mark as paid'), findsNothing);
    await back(tester);
    expect(find.text('Paid'), findsOneWidget);
  });

  testWidgets('deleting a bill keeps its transactions', (tester) async {
    bills.put('Rent');
    await open(tester);
    await tapOn(tester, find.text('Rent'));
    await tapOn(tester, find.text('Mark as paid'));
    await tapOn(tester, find.text('Confirm payment'));
    await tapOn(tester, find.byTooltip('Edit bill'));
    await tapOn(tester, find.text('Delete bill'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No bills yet'), findsOneWidget);
    expect(transactions.stored, hasLength(1));
  });

  testWidgets('a deleted transaction still shows as a payment', (tester) async {
    bills.put('Rent');
    bills.payments['gone'] = (billId: 'Rent', dueDate: DateTime(2026, 11, 28));
    await open(tester);
    await tapOn(tester, find.text('Rent'));
    expect(find.text('Transaction deleted'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('opening after a load failure tries again', (tester) async {
    bills.loadError = const AppFailure('No connection');
    await start(tester);
    expect(find.textContaining('Could not load'), findsOneWidget);
    await tapOn(tester, find.text('Bills'));
    expect(find.text('No connection'), findsOneWidget);
    bills.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('No bills yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    const name = 'A very long bill name that does not fit on one line at all';
    bills.put(name, amount: 100000000000, due: DateTime(2026, 12));
    await start(tester, size: const Size(320, 568));
    await tapOn(tester, find.text('Bills'));
    await tapOn(tester, find.text(name));
    await tapOn(tester, find.text('Mark as paid'));
    await tapOn(tester, find.text('Confirm payment'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a payment that fails keeps the form', (tester) async {
    bills.put('Rent');
    await open(tester);
    await tapOn(tester, find.text('Rent'));
    await tapOn(tester, find.text('Mark as paid'));
    await tester.enterText(field('paid amount'), '12.34');
    bills.changeError = const AppFailure('No luck');
    await tapOn(tester, find.text('Confirm payment'));
    expect(find.text('No luck'), findsWidgets);
    expect(find.text('12.34'), findsOneWidget);
  });
}
