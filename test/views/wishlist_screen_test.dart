import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_bill_repository.dart';
import '../support/fake_budget_repository.dart';
import '../support/fake_overview_repository.dart';
import '../support/fake_reminder_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/fake_wishlist_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeWishlistRepository wishlist;
  late FakeOverviewRepository overview;
  late FakeBudgetRepository budgets;
  late FakeBillRepository bills;
  late FakeReminderRepository reminders;
  setUp(() {
    transactions = FakeTransactionRepository();
    wishlist = FakeWishlistRepository(transactions);
    overview = FakeOverviewRepository(transactions);
    budgets = FakeBudgetRepository(transactions);
    bills = FakeBillRepository(transactions);
    reminders = FakeReminderRepository();
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1000),
  }) => openTestApp(
    tester,
    size: size,
    transactions: transactions,
    wishlist: wishlist,
    overview: overview,
    budgets: budgets,
    bills: bills,
    reminders: reminders,
  );
  Future<void> open(WidgetTester tester) async {
    await start(tester);
    await tapOn(tester, find.text('Wishlist'));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds an item, which has to wait, and edits it', (tester) async {
    await open(tester);
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
    await tapOn(tester, find.text('Add item'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a name'), findsOneWidget);
    await tester.enterText(field('wish name'), 'Headphones');
    await tester.enterText(field('wish price'), '899');
    await tester.enterText(field('wish reason'), 'Old ones broke');
    await tapOn(tester, find.text('Need'));
    await tapOn(tester, find.text('3 days'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Still waiting'), findsOneWidget);
    expect(
      find.text('RM 899.00 · Need · until Sun, 27 Dec 2026'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('Headphones'));
    expect(find.text('Old ones broke'), findsOneWidget);
    expect(find.text('Buy it'), findsNothing);
    expect(find.text('Skip it'), findsNothing);
    await tapOn(tester, find.byTooltip('Edit item'));
    await tapOn(tester, find.text('30 days'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Decide from Sat, 23 Jan 2027'), findsOneWidget);
  });

  testWidgets('skipping adds to the money not spent', (tester) async {
    wishlist.put('Chair', price: 120000);
    await start(tester);
    expect(find.text('1 ready to decide'), findsOneWidget);
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Chair'));
    wishlist.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Skip'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    wishlist.changeError = null;
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Skip'));
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.byTooltip('Edit item'), findsNothing);
    await back(tester);
    expect(find.text('Money you didn’t spend'), findsOneWidget);
    expect(find.text('RM 1,200.00'), findsOneWidget);
    await back(tester);
    expect(find.text('RM 1,200.00 you didn’t spend'), findsOneWidget);
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });

  testWidgets('buying adds a transaction, kept when the item is deleted', (
    tester,
  ) async {
    wishlist.put('Chair');
    await open(tester);
    await tapOn(tester, find.text('Chair'));
    await tapOn(tester, find.text('Buy it'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(find.text('Choose a category'), findsOneWidget);
    await tester.enterText(field('paid amount'), '80');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(find.text('Bought'), findsOneWidget);
    await tapOn(tester, find.text('Delete item'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
    await back(tester);
    await scrollTo(tester, find.text('-RM 80.00'));
    expect(find.text('-RM 80.00'), findsOneWidget);
  });

  void addSalary(int amount) => transactions.put(
    testTransaction(
      'salary',
      type: EntryType.income,
      categoryId: 'salary',
      amount: amount,
    ),
  );

  testWidgets('weighs prices against the month, what fits first', (
    tester,
  ) async {
    addSalary(100000);
    bills.put('Rent', amount: 60000);
    wishlist
      ..put('Sofa', price: 50000, addedOn: DateTime(2026, 12, 1))
      ..put('Lamp', price: 9000);
    await open(tester);
    expect(find.text('RM 500.00 · Want · Better to wait'), findsOneWidget);
    expect(find.text('RM 90.00 · Want · Fits this month'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Lamp')).dy,
      lessThan(tester.getTopLeft(find.text('Sofa')).dy),
    );
    await tapOn(tester, find.text('Sofa'));
    expect(
      find.text(
        'This is RM 100.00 more than the RM 400.00 you have left this month.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Bills of RM 600.00'), findsOneWidget);
  });

  testWidgets('warns about budgets, for all spending and the category', (
    tester,
  ) async {
    addSalary(100000);
    budgets
      ..put('all', limit: 8000)
      ..put('food', categoryId: 'food', limit: 5000);
    wishlist.put('Lamp', price: 9000);
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    expect(find.text('Better to wait'), findsOneWidget);
    expect(find.textContaining('RM 10.00 over your budget'), findsOneWidget);
    await tapOn(tester, find.text('Buy it'));
    expect(find.textContaining('Food budget'), findsNothing);
    await tapOn(tester, find.text('Food'));
    expect(
      find.text(
        'This would put you RM 40.00 over your Food budget this month.',
      ),
      findsOneWidget,
    );
    await tester.enterText(field('paid amount'), '50');
    await tester.pumpAndSettle();
    expect(find.textContaining('Food budget'), findsNothing);
  });

  testWidgets('comparing with the month can be tried again', (tester) async {
    wishlist.put('Lamp');
    await start(tester);
    overview.error = const AppFailure('No connection');
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Lamp'));
    expect(find.textContaining('Could not compare'), findsOneWidget);
    overview.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.textContaining('No income is recorded'), findsOneWidget);
  });

  testWidgets('offers a reminder while waiting', (tester) async {
    wishlist.put('Lamp', addedOn: DateTime(2026, 12, 24));
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    await tapOn(tester, find.text('Remind me when the wait is over'));
    await tapOn(tester, find.text('Bills and wishlist'));
    expect(reminders.titles, ['Your wait for Lamp is over']);
    await back(tester);
    expect(find.text('Remind me when the wait is over'), findsNothing);
  });

  testWidgets('bill reminders work when the wishlist cannot load', (
    tester,
  ) async {
    reminders.settings = const ReminderSettings(enabled: true);
    wishlist.loadError = const AppFailure('The database is not set up yet.');
    bills.put('Rent');
    await start(tester);
    expect(reminders.titles, contains('Rent is due today'));
  });

  testWidgets('opening after a load failure tries again', (tester) async {
    wishlist.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    wishlist.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    const name = 'A very long item name that does not fit on one line at all';
    wishlist.put(name, price: 100000000000, reason: 'long words ' * 18);
    await start(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text(name));
    await scrollTo(tester, find.text('Buy it'));
    await tapOn(tester, find.text('Buy it'));
    expect(tester.takeException(), isNull);
  });
}
