import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/waiting_transaction.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_budget_repository.dart';
import '../support/fake_category_repository.dart';
import '../support/fake_device.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_overview_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

const _down = OfflineFailure();

void main() {
  late FakeTransactionRepository server;
  late FakeAuthRepository auth;
  late FakeCategoryRepository categories;
  late FakeWaitingTransactionRepository waiting;
  setUp(() {
    server = FakeTransactionRepository();
    auth = FakeAuthRepository()..saved = testAccount;
    categories = FakeCategoryRepository();
    waiting = FakeWaitingTransactionRepository();
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 1000)}) =>
      openTestApp(
        tester,
        size: size,
        auth: auth,
        categories: categories,
        transactions: server,
        waiting: waiting,
      );
  Future<void> add(WidgetTester tester, String line) async {
    await tapOn(tester, find.text('Add transaction').last);
    await tester.enterText(find.byKey(const ValueKey('typed')), line);
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Save'));
  }

  WaitingTransaction stored(String id, {String? problem}) => WaitingTransaction(
    id,
    TransactionDraft(
      type: EntryType.expense,
      categoryId: 'food',
      amount: 1250,
      date: DateTime(2026, 12, 24),
      note: 'Lunch',
    ),
    problem: problem,
  );

  testWidgets('adds offline, and sends it by itself later', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('Waiting to send'), findsNothing);
    server.changeError = _down;
    await add(tester, 'lunch 12.50');
    expect(find.text('New transaction'), findsNothing);
    expect(find.text('Waiting to send'), findsOneWidget);
    expect(find.text('-RM 12.50'), findsOneWidget);
    expect(
      find.text('1 waiting transaction not counted: RM\u00a012.50 spent'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('Overview'));
    expect(find.textContaining('not counted'), findsOneWidget);

    server.changeError = null;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(server.stored.values.single.note, 'Lunch');
    expect(find.textContaining('not counted'), findsNothing);
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('Waiting to send'), findsNothing);
    expect(find.text('-RM 12.50'), findsOneWidget);
  });

  testWidgets('sends nothing while the app is not in front', (tester) async {
    await open(tester);
    server.changeError = _down;
    await add(tester, 'lunch 12.50');
    server.changeError = null;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(minutes: 5));
    expect(server.stored, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(server.stored, hasLength(1));
  }, skip: Platform.isAndroid); // A hidden app draws nothing to wait for.

  testWidgets('opens and adds without a connection', (tester) async {
    auth
      ..onDevice = testAccount
      ..error = _down;
    final remote = categories.stored;
    categories.error = _down;
    server
      ..loadError = _down
      ..changeError = _down;
    final accounts = FakeMoneyAccountRepository(server);
    await openTestApp(
      tester,
      size: const Size(360, 1000),
      auth: auth,
      categories: categories,
      transactions: server,
      waiting: waiting,
      moneyAccounts: accounts,
      categoriesCopy: FakeSavedCopy<List<Category>>()
        ..owner = testAccount.id
        ..value = remote,
      moneyAccountsCopy: FakeSavedCopy<Loaded<List<MoneyAccount>>>()
        ..owner = testAccount.id
        ..value = Loaded(const [
          MoneyAccount(
            id: 'cash',
            name: 'Cash',
            kind: MoneyAccountKind.cash,
            opening: 0,
            balance: 0,
          ),
        ], DateTime(2026, 12, 23, 9, 5)),
      recentCopy: FakeSavedCopy<List<Transaction>>()
        ..owner = testAccount.id
        ..value = [testTransaction('1', note: 'Zus', categoryId: 'bills')],
    );
    await tapOn(tester, find.text('Transactions'));
    await add(tester, 'zus 9');
    final item = waiting.stored[testAccount.id]!.single;
    expect(item.draft.categoryId, 'bills', reason: 'learned from the copy');

    auth.error = null;
    categories
      ..error = null
      ..stored = [...remote, testCategory('new', 'New')];
    server
      ..loadError = null
      ..changeError = null;
    categories.calls.clear();
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(server.stored, hasLength(1));
    expect(categories.calls, isNotEmpty, reason: 'everything loads again');
    expect(find.text('-RM 9.00'), findsOneWidget);
  });

  testWidgets('loads everything once a connection is back', (tester) async {
    auth
      ..onDevice = testAccount
      ..error = _down;
    server
      ..put(testTransaction('1', note: 'Groceries'))
      ..loadError = _down;
    await open(tester);
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('Groceries'), findsNothing);
    expect(find.textContaining('Cannot reach'), findsOneWidget);
    auth.error = null;
    server.loadError = null;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.textContaining('Cannot reach'), findsNothing);
  });

  testWidgets('changes, deletes and explains one that waits', (tester) async {
    waiting.stored[testAccount.id] = [
      stored('1', problem: 'This category is no longer available.'),
    ];
    server.changeError = const AppFailure('This category is not there.');
    await open(tester);
    await tapOn(tester, find.text('Transactions'));
    expect(
      find.text('Needs attention: This category is not there.'),
      findsOneWidget,
    );
    server.changeError = _down;
    await tapOn(tester, find.text('Food'));
    expect(find.text('Edit transaction'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('amount')), '20');
    await tapOn(tester, find.text('Save'));
    expect(find.text('-RM 20.00'), findsOneWidget);
    expect(find.textContaining('Needs attention'), findsNothing);

    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Delete transaction'));
    await tapOn(tester, find.text('Cancel'));
    expect(find.text('Edit transaction'), findsOneWidget);
    await tapOn(tester, find.text('Delete transaction'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('Edit transaction'), findsNothing);
    expect(find.text('Waiting to send'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('warns before signing out with something unsent', (tester) async {
    server.changeError = _down;
    waiting.stored[testAccount.id] = [stored('1'), stored('2')];
    await open(tester);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Sign out'));
    expect(
      find.text('2 transactions have not been sent and will be lost.'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('Cancel'));
    expect(auth.calls, isNot(contains('signOut')));
    await tapOn(tester, find.text('Sign out'));
    await tapOn(tester, find.text('Sign out anyway'));
    expect(auth.calls, contains('signOut'));
    expect(waiting.stored, isEmpty);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    server.changeError = _down;
    waiting.stored[testAccount.id] = [stored('1', problem: 'Category gone.')];
    await open(tester, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.textContaining('Needs attention'));
    expect(tester.takeException(), isNull);
  });

  group('saved data', () {
    late FakeOverviewRepository overview;
    late FakeMoneyAccountRepository accounts;
    late FakeBudgetRepository budgets;
    Future<void> openSaved(
      WidgetTester tester, {
      DateTime? month,
      Size size = const Size(360, 2000),
    }) {
      auth
        ..onDevice = testAccount
        ..error = _down;
      server
        ..put(testTransaction('1', note: 'Groceries', amount: 300))
        ..loadError = _down;
      overview = FakeOverviewRepository(server)..error = _down;
      budgets = FakeBudgetRepository(server)
        ..put('b', categoryId: 'food')
        ..loadError = _down;
      accounts = FakeMoneyAccountRepository(server)
        ..put('bank')
        ..put('cash')
        ..loadError = _down;
      final saved = MonthSummary(
        totals: const [
          CategoryTotal(
            type: EntryType.expense,
            categoryId: 'food',
            amount: 4200,
          ),
        ],
        recent: [testTransaction('old', note: 'Old lunch', amount: 4200)],
      );
      return openTestApp(
        tester,
        size: size,
        auth: auth,
        categories: categories,
        transactions: server,
        waiting: waiting,
        overview: overview,
        moneyAccounts: accounts,
        budgets: budgets,
        transactionsCopy: FakeSavedCopy<Loaded<SavedTransactions>>()
          ..owner = testAccount.id
          ..value = Loaded((
            month: month ?? DateTime(2026, 12),
            items: [testTransaction('old', note: 'Old lunch', amount: 4200)],
            hasMore: true,
          ), DateTime(2026, 12, 23, 14, 20)),
        budgetsCopy: FakeSavedCopy<Loaded<SavedBudgets>>()
          ..owner = testAccount.id
          ..value = Loaded((
            month: month ?? DateTime(2026, 12),
            budgets: const [
              BudgetProgress(
                Budget(
                  id: 'b',
                  categoryId: 'food',
                  limit: 10000,
                  alertThreshold: 80,
                ),
                4200,
              ),
            ],
          ), DateTime(2026, 12, 23, 14, 20)),
        overviewCopy: FakeSavedCopy<Loaded<SavedMonth>>()
          ..owner = testAccount.id
          ..value = Loaded((
            month: month ?? DateTime(2026, 12),
            summary: saved,
          ), DateTime(2026, 12, 23, 14, 20)),
        moneyAccountsCopy: FakeSavedCopy<Loaded<List<MoneyAccount>>>()
          ..owner = testAccount.id
          ..value = Loaded(const [
            MoneyAccount(
              id: 'bank',
              name: 'Bank',
              kind: MoneyAccountKind.bank,
              opening: 0,
              balance: 5000,
            ),
            MoneyAccount(
              id: 'cash',
              name: 'Cash',
              kind: MoneyAccountKind.cash,
              opening: 0,
              balance: 100,
            ),
          ], DateTime(2026, 12, 20, 9, 5)),
      );
    }

    testWidgets('can be seen but not changed, until connected', (tester) async {
      await openSaved(tester);
      expect(find.text('Updated yesterday, 2:20 PM'), findsOneWidget);
      expect(
        find.text('RM 51.00 in 2 accounts\nUpdated Sun, 20 Dec 2026, 9:05 AM'),
        findsOneWidget,
      );
      await tapOn(tester, find.textContaining('Old lunch'));
      expect(find.text('Edit transaction'), findsNothing);

      await tapOn(tester, find.text('Money accounts'));
      expect(find.text('RM 50.00'), findsOneWidget);
      expect(find.text('Updated Sun, 20 Dec 2026, 9:05 AM'), findsOneWidget);
      expect(find.text('Add account'), findsNothing);
      expect(find.text('Move money'), findsNothing);
      await tapOn(tester, find.text('Bank'));
      expect(find.text('RM 50.00'), findsOneWidget);
      expect(find.text('Correct the balance'), findsNothing);
      expect(find.byTooltip('Edit account'), findsNothing);

      auth.error = null;
      server.loadError = null;
      overview.error = null;
      accounts.loadError = null;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Correct the balance'), findsOneWidget);
      expect(find.textContaining('Updated'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Add account'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('Updated'), findsNothing);
      await tapOn(tester, find.textContaining('Groceries'));
      expect(find.text('Edit transaction'), findsOneWidget);
    });

    testWidgets('of transactions and budgets is view only too', (tester) async {
      await openSaved(tester);
      await tapOn(tester, find.text('Transactions'));
      expect(find.text('Updated yesterday, 2:20 PM'), findsOneWidget);
      expect(find.textContaining('Only the newest 50'), findsOneWidget);
      await tapOn(tester, find.text('Old lunch'));
      expect(find.text('Edit transaction'), findsNothing);
      // One that waits can still be added and changed.
      server.changeError = _down;
      await add(tester, 'lunch 12.50');
      expect(find.text('Old lunch'), findsOneWidget);
      await tapOn(tester, find.text('-RM 12.50'));
      expect(find.text('Edit transaction'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('amount')), '20');
      await tapOn(tester, find.text('Save'));
      expect(find.text('-RM 20.00'), findsOneWidget);

      await tapOn(tester, find.text('Budgets'));
      expect(find.text('Updated yesterday, 2:20 PM'), findsOneWidget);
      expect(find.text('RM 58.00 left'), findsOneWidget);
      expect(find.text('Add budget'), findsNothing);
      await tapOn(tester, find.text('RM 58.00 left'));
      expect(find.text('Edit budget'), findsNothing);

      auth.error = null;
      server
        ..loadError = null
        ..changeError = null;
      budgets.loadError = null;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.textContaining('Updated'), findsNothing);
      await tapOn(tester, find.text('RM 77.00 left'));
      expect(find.text('Edit budget'), findsOneWidget);
    });

    testWidgets('of another month still leaves the rest reachable', (
      tester,
    ) async {
      await openSaved(tester, month: DateTime(2026, 11));
      expect(find.textContaining('Old lunch'), findsNothing);
      expect(find.text('Updated yesterday, 2:20 PM'), findsNothing);
      await tapOn(tester, find.text('Money accounts'));
      expect(find.text('RM 50.00'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openSaved(tester, size: const Size(360, 640));
      expect(tester.takeException(), isNull);
      await scrollTo(tester, find.text('Money accounts'));
      await tapOn(tester, find.text('Money accounts'));
      await scrollTo(tester, find.textContaining('Updated'));
      expect(tester.takeException(), isNull);
      await scrollTo(tester, find.text('RM 50.00'));
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final (tab, text) in [(1, 'Only the newest'), (2, 'left')]) {
        await tester.tap(find.byType(NavigationDestination).at(tab));
        await tester.pumpAndSettle();
        await scrollTo(tester, find.textContaining(text));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
