import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_budget_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBudgetRepository budgets;
  setUp(() {
    transactions = FakeTransactionRepository()
      ..put(testTransaction('t', amount: 8500));
    budgets = FakeBudgetRepository(transactions);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 900),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      budgets: budgets,
    );
    await tapOn(tester, find.text('Budgets'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds a budget', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add budget'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Choose what the budget is for'), findsOneWidget);
    expect(find.textContaining('Enter a limit'), findsOneWidget);
    await tapOn(tester, find.text('Budget for').last);
    expect(find.text('Salary'), findsNothing, reason: 'expenses only');
    await tapOn(tester, find.text('Food').last);
    await tester.enterText(field('limit'), '200');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Budget saved'), findsOneWidget);
    expect(find.text('RM 85.00 of RM 200.00'), findsOneWidget);
    expect(find.text('RM 115.00 left'), findsOneWidget);
  });

  testWidgets('a budgeted category is not offered again', (tester) async {
    budgets.put('b', categoryId: 'food');
    await open(tester);
    await tapOn(tester, find.text('Add budget'));
    await tapOn(tester, find.text('Budget for').last);
    expect(find.text('All spending'), findsWidgets);
    // Only the card behind the sheet still says Food.
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('warns near the limit and past it', (tester) async {
    budgets
      ..put('all', limit: 10000)
      ..put('food', categoryId: 'food', limit: 5000)
      ..put('bills', categoryId: 'bills', limit: 5000);
    await open(tester);
    expect(find.text('Close to limit: RM 15.00 left'), findsOneWidget);
    expect(find.text('Over by RM 35.00'), findsOneWidget);
    expect(find.text('RM 50.00 left'), findsOneWidget);
  });

  testWidgets('follows changes to transactions', (tester) async {
    budgets.put('food', categoryId: 'food', limit: 20000);
    await open(tester);
    await tapOn(tester, find.text('Overview'));
    await scrollTo(tester, find.text('-RM 85.00'));
    await tapOn(tester, find.text('-RM 85.00'));
    await tester.enterText(field('amount'), '250');
    await tapOn(tester, find.text('Save'));
    await tapOn(tester, find.text('Budgets'));
    expect(find.text('Over by RM 50.00'), findsOneWidget);
  });

  testWidgets('copies the previous month or says there is none', (
    tester,
  ) async {
    budgets.put('dec', categoryId: 'food', limit: 20000);
    await open(tester);
    await tapOn(tester, find.byTooltip('Next month'));
    await tapOn(tester, find.text('Copy from December 2026'));
    expect(find.text('RM 0.00 of RM 200.00'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Previous month'));
    await tapOn(tester, find.byTooltip('Previous month'));
    await tapOn(tester, find.text('Copy from October 2026'));
    // Snack bars queue: let the first one leave.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('no budgets in October 2026'), findsOneWidget);
  });

  testWidgets('deletes after confirmation', (tester) async {
    budgets.put('food', categoryId: 'food');
    await open(tester);
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Delete budget'));
    expect(budgets.changes, isEmpty);
    await tapOn(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(find.text('No budgets yet'), findsOneWidget);
  });

  testWidgets('deleting a category warns about its budgets', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Categories'));
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Delete category'));
    expect(find.textContaining('budgets in every month'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    budgets.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('Add budget'), findsNothing);
    budgets.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('No budgets yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    budgets.put('all', limit: 100000000000);
    await open(tester, size: const Size(320, 568));
    await tapOn(tester, find.text('All spending'));
    expect(tester.takeException(), isNull);
  });
}
