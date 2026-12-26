import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository accounts;
  late FakeBillRepository bills;
  setUp(() {
    transactions = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(transactions);
    bills = FakeBillRepository(transactions);
  });

  /// November with an income of [income] and spending of RM 30.00.
  void november(int income) => transactions
    ..put(
      testTransaction(
        'pay',
        type: EntryType.income,
        categoryId: 'salary',
        amount: income,
        date: DateTime(2026, 11, 5),
      ),
    )
    ..put(testTransaction('food', amount: 3000, date: DateTime(2026, 11, 6)));

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1200),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      moneyAccounts: accounts,
      bills: bills,
    );
    await scrollTo(tester, find.text('Money accounts'));
    await tapOn(tester, find.text('Money accounts'));
    if (accounts.accounts.isEmpty) return;
    await scrollTo(tester, find.text('Cash forecast'));
    await tapOn(tester, find.text('Cash forecast'));
  }

  testWidgets('shows what should be left, step by step', (tester) async {
    november(5000);
    accounts.put('Bank');
    bills.put('Rent', amount: 1000);
    await open(tester);
    expect(find.text('You should have enough'), findsOneWidget);
    // 100 + 50 - 10 - 7, then + 50 - 10 - 31.
    expect(
      find.text('About RM 142.00 left at the end of January 2027.'),
      findsOneWidget,
    );
    expect(find.text('Rest of December 2026'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsOneWidget);
    expect(find.text('RM 133.00'), findsNWidgets(2));
  });

  testWidgets('warns when money could run out', (tester) async {
    november(1);
    accounts.put('Bank', opening: 0);
    await open(tester);
    expect(find.text('You could run short'), findsOneWidget);
    expect(
      find.text('About RM 6.99 too little by the end of December 2026.'),
      findsOneWidget,
    );
  });

  testWidgets('is offered once there is a money account', (tester) async {
    await open(tester);
    expect(find.text('No money accounts yet'), findsOneWidget);
    expect(find.text('Cash forecast'), findsNothing);
  });

  testWidgets('says when there is not enough to learn from', (tester) async {
    accounts.put('Bank');
    await open(tester);
    expect(find.text('Not enough recorded yet'), findsOneWidget);
    // Deleted on another device meanwhile.
    accounts.accounts.clear();
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Add a money account first'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    november(5000);
    accounts.put('Bank');
    bills.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    bills.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('You should have enough'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    november(100000000000);
    accounts.put('Bank', opening: 100000000000);
    await open(tester, size: const Size(320, 568));
    await scrollTo(tester, find.textContaining('This is an estimate'));
    expect(tester.takeException(), isNull);
  });
}
