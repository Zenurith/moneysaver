import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/models/finance.dart';
import 'package:pratical/widgets/choice_pill.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/fake_wishlist_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository accounts;
  late FakeBillRepository bills;
  late FakeWishlistRepository wishlist;
  setUp(() {
    transactions = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(transactions);
    bills = FakeBillRepository(transactions);
    wishlist = FakeWishlistRepository(transactions);
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1000),
  }) => openTestApp(
    tester,
    size: size,
    transactions: transactions,
    moneyAccounts: accounts,
    bills: bills,
    wishlist: wishlist,
  );
  Future<void> open(WidgetTester tester, {Size? size}) async {
    await start(tester, size: size ?? const Size(360, 1000));
    await scrollTo(tester, find.text('Money accounts'));
    await tapOn(tester, find.text('Money accounts'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));
  Finder pill(String label) => find.widgetWithText(ChoicePill, label);
  bool selected(WidgetTester tester, String label) =>
      tester.widget<ChoicePill>(pill(label)).selected;

  testWidgets('adds, edits and deletes an account', (tester) async {
    await open(tester);
    expect(find.text('No money accounts yet'), findsOneWidget);
    await tapOn(tester, find.text('Add account'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a name'), findsOneWidget);
    expect(find.textContaining('or 0'), findsOneWidget);
    await tester.enterText(field('account name'), 'Wallet');
    await tapOn(tester, pill('Cash'));
    await tester.enterText(field('opening balance'), '0');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 0.00'), findsNWidgets(2));
    expect(find.text('Move money'), findsNothing, reason: 'only one account');
    expect(accounts.accounts.values.single.kind, MoneyAccountKind.cash);

    await tapOn(tester, find.text('Wallet'));
    await tapOn(tester, find.byTooltip('Edit account'));
    await tester.enterText(field('opening balance'), '25');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 25.00'), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('RM 25.00 in 1 account'), findsOneWidget);
    await tapOn(tester, find.text('Money accounts'));
    await tapOn(tester, find.text('Wallet'));
    await tapOn(tester, find.byTooltip('Edit account'));
    await tapOn(tester, find.text('Delete money account'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No money accounts yet'), findsOneWidget);
  });

  testWidgets('moves money, then undoes it', (tester) async {
    accounts
      ..put('Bank')
      ..put('Cash', opening: 0, kind: MoneyAccountKind.cash);
    await open(tester);
    await tapOn(tester, find.text('Move money'));
    await tester.enterText(field('transfer amount'), '40');
    Finder choice(String side, String label) =>
        find.descendant(of: field(side), matching: pill(label));
    await tapOn(tester, find.text('Move money').last);
    expect(find.text('Choose both accounts'), findsOneWidget);
    await tapOn(tester, choice('from', 'Bank'));
    expect(choice('to', 'Bank'), findsNothing);
    await tapOn(tester, choice('to', 'Cash'));
    await tapOn(tester, find.text('Move money').last);
    expect(find.text('RM 60.00'), findsOneWidget);
    expect(find.text('RM 40.00'), findsOneWidget);
    expect(find.text('RM 100.00'), findsOneWidget, reason: 'same total');
    expect(transactions.stored, isEmpty);

    // It is in the history of both accounts, and can be deleted in either.
    await tapOn(tester, find.text('Cash'));
    expect(find.text('From Bank'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Bank'));
    await tapOn(tester, find.text('To Cash'));
    expect(find.text('RM 40.00 from Bank to Cash'), findsOneWidget);
    accounts.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Delete transfer'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No connection'), findsOneWidget);
    accounts.changeError = null;
    await tapOn(tester, find.text('Delete transfer'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('To Cash'), findsNothing);
    expect(find.text('RM 100.00'), findsNWidgets(2));
  });

  testWidgets('corrects a balance, then undoes it', (tester) async {
    accounts.put('Cash', opening: 5000, kind: MoneyAccountKind.cash);
    await open(tester);
    await tapOn(tester, find.text('Cash'));
    await tapOn(tester, find.text('Correct the balance'));
    expect(find.textContaining('RM 50.00 recorded'), findsOneWidget);
    await tapOn(tester, find.text('Correct balance'));
    expect(find.textContaining('or 0'), findsOneWidget);
    await tester.enterText(field('real balance'), '50');
    await tester.pump();
    expect(find.textContaining('This matches'), findsOneWidget);
    await tester.enterText(field('real balance'), '60');
    await tester.pump();
    expect(find.textContaining('RM 10.00 more than'), findsOneWidget);
    await tester.enterText(field('real balance'), '45');
    await tester.pump();
    expect(find.textContaining('RM 5.00 less than'), findsOneWidget);
    accounts.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Correct balance'));
    expect(find.text('No connection'), findsOneWidget);
    accounts.changeError = null;
    await tapOn(tester, find.text('Correct balance'));
    expect(find.text('Balance RM 45.00'), findsOneWidget);
    expect(transactions.stored, isEmpty);

    await tapOn(tester, find.text('Balance corrected'));
    expect(find.textContaining('RM 5.00 less in Cash'), findsOneWidget);
    await tapOn(tester, find.text('Delete correction'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('Balance corrected'), findsNothing);
    expect(find.text('RM 50.00'), findsNWidgets(2));
  });

  testWidgets('spending uses the account used last', (tester) async {
    accounts
      ..put('Bank')
      ..put('Cash', opening: 5000, kind: MoneyAccountKind.cash);
    transactions.put(testTransaction('old', amount: 1000));
    await start(tester);
    await tapOn(tester, find.text('Transactions'));
    // An older transaction without an account stays that way.
    await tapOn(tester, find.text('-RM 10.00'));
    expect(selected(tester, 'No account'), isTrue);
    await tapOn(tester, find.text('Save'));
    expect(transactions.stored['old']!.moneyAccountId, isNull);

    Future<void> add(String? account) async {
      await tapOn(tester, find.text('Add transaction'));
      await tester.enterText(field('amount'), '15');
      await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
      if (account != null) await tapOn(tester, pill(account));
    }

    await add('Cash');
    await tapOn(tester, find.text('Save'));
    await add(null);
    expect(selected(tester, 'Cash'), isTrue);
    await tapOn(tester, find.text('Save'));
    await tapOn(tester, find.text('Overview'));
    // 100 + 50, less two times 15.
    expect(find.text('RM 120.00 in 2 accounts'), findsOneWidget);
  });

  testWidgets('shows the history of an account by month', (tester) async {
    accounts.put('Bank');
    transactions
      ..put(
        testTransaction(
          'old',
          amount: 2000,
          moneyAccountId: 'Bank',
          date: DateTime(2026, 11, 5),
          note: 'Groceries',
        ),
      )
      ..put(
        testTransaction(
          'pay',
          type: EntryType.income,
          categoryId: 'salary',
          amount: 50000,
          moneyAccountId: 'Bank',
        ),
      )
      ..put(testTransaction('other', amount: 100));
    await open(tester);
    await tapOn(tester, find.text('Bank'));
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('+RM 500.00'), findsOneWidget);
    expect(find.text('Balance RM 580.00'), findsOneWidget);
    // November ended with what December started with.
    expect(find.text('RM 80.00'), findsNWidgets(2));
    expect(find.text('-RM 1.00'), findsNothing, reason: 'has no account');
    expect(find.text('Balance when you added it'), findsOneWidget);

    // A change shows up at once.
    await tapOn(tester, find.textContaining('Groceries'));
    await tester.enterText(field('amount'), '30');
    await tapOn(tester, find.text('Save'));
    expect(find.text('-RM 30.00'), findsOneWidget);
    expect(find.text('RM 570.00'), findsNWidgets(2));
    expect(transactions.stored['old']!.moneyAccountId, 'Bank');
  });

  testWidgets('loads more of a long history while scrolling', (tester) async {
    accounts.put('Bank', opening: 0);
    for (var i = 0; i < 70; i++) {
      transactions.put(
        testTransaction('$i', amount: 100, moneyAccountId: 'Bank'),
      );
    }
    await open(tester);
    await tapOn(tester, find.text('Bank'));
    expect(accounts.historyLoads, hasLength(1));
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pumpAndSettle();
    }
    expect(find.text('Balance when you added it'), findsOneWidget);
    expect(accounts.historyLoads, hasLength(2));
    expect(find.text('Balance RM -1.00'), findsNothing);
    expect(find.text('Balance -RM 1.00'), findsOneWidget);
  });

  testWidgets('the history can be loaded again after a failure', (
    tester,
  ) async {
    accounts.put('Bank');
    await open(tester);
    accounts.loadError = const AppFailure('No connection');
    await tapOn(tester, find.text('Bank'));
    expect(find.text('No connection'), findsOneWidget);
    accounts.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Balance when you added it'), findsOneWidget);
  });

  testWidgets('filters the transactions by account', (tester) async {
    accounts
      ..put('Bank')
      ..put('Cash', kind: MoneyAccountKind.cash);
    transactions
      ..put(testTransaction('a', amount: 100, moneyAccountId: 'Bank'))
      ..put(testTransaction('c', amount: 300, moneyAccountId: 'Cash'));
    await start(tester);
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('All accounts'));
    await tapOn(tester, find.text('Cash').last);
    expect(find.text('-RM 3.00'), findsOneWidget);
    expect(find.text('-RM 1.00'), findsNothing);

    // Deleting the account on show brings the others back.
    await tapOn(tester, find.text('Overview'));
    await scrollTo(tester, find.text('Money accounts'));
    await tapOn(tester, find.text('Money accounts'));
    await tapOn(tester, find.text('Cash'));
    await tapOn(tester, find.byTooltip('Edit account'));
    await tapOn(tester, find.text('Delete money account'));
    await tapOn(tester, find.text('Delete'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('All accounts'), findsOneWidget);
    expect(find.text('-RM 1.00'), findsOneWidget);
  });

  testWidgets('forms do not mention accounts to people without any', (
    tester,
  ) async {
    await start(tester);
    await tapOn(tester, find.text('Add transaction'));
    expect(find.text('No account'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('All accounts'), findsNothing);
  });

  testWidgets('bills and wishlist items are paid from an account', (
    tester,
  ) async {
    accounts.put('Bank');
    bills.put('Rent', amount: 3000);
    wishlist.put('Chair', price: 2000);
    await start(tester);
    await scrollTo(tester, find.text('Bills'));
    await tapOn(tester, find.text('Bills'));
    await tapOn(tester, find.text('Rent'));
    await tapOn(tester, find.text('Mark as paid'));
    expect(selected(tester, 'Bank'), isTrue, reason: 'the only account');
    await tapOn(tester, find.text('Confirm payment'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('RM 70.00 in 1 account'), findsOneWidget);

    await scrollTo(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Chair'));
    await tapOn(tester, find.text('Buy it'));
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(transactions.stored.values.map((t) => t.moneyAccountId), [
      'Bank',
      'Bank',
    ]);
  });

  testWidgets('deleting an account keeps its transactions', (tester) async {
    accounts.put('Bank');
    transactions.put(testTransaction('t', moneyAccountId: 'Bank'));
    await open(tester);
    await tapOn(tester, find.text('Bank'));
    await tapOn(tester, find.byTooltip('Edit account'));
    await tapOn(tester, find.text('Delete money account'));
    await tapOn(tester, find.text('Delete'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Save'));
    expect(transactions.stored['t']!.moneyAccountId, isNull);
  });

  testWidgets('opening after a load failure tries again', (tester) async {
    accounts.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    accounts.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('No money accounts yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text and amounts', (tester) async {
    const name = 'A very long account name that needs room';
    accounts
      ..put(name, opening: 100000000000)
      ..put('Another very long account name here', opening: 99999999999);
    transactions.put(
      testTransaction(
        't',
        amount: 100000000000,
        note: 'A long note that does not fit',
        moneyAccountId: name,
      ),
    );
    await open(tester, size: const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text(name));
    await tapOn(tester, find.text(name));
    expect(tester.takeException(), isNull);
    await scrollTo(tester, find.text('Balance when you added it'));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Move money'));
    expect(tester.takeException(), isNull);
  });
}
