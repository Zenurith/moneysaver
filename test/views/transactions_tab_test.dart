import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_category_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository repository;
  late FakeCategoryRepository categories;
  setUp(() {
    repository = FakeTransactionRepository();
    categories = FakeCategoryRepository();
  });

  Future<void> open(WidgetTester tester) async {
    // Tall enough to show the list below the filters.
    await openTestApp(
      tester,
      size: const Size(360, 1000),
      transactions: repository,
      categories: categories,
    );
    await tapOn(tester, find.text('Transactions'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds an expense', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter an amount'), findsOneWidget);
    expect(find.text('Choose a category'), findsOneWidget);

    await tester.enterText(field('amount'), '15.50');
    await tester.enterText(field('note'), 'Lunch');
    await tapOn(tester, find.text('Food').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('New transaction'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Thu, 24 Dec 2026'), findsOneWidget);
    expect(repository.stored.values.single.amount, 1550);
  });

  testWidgets('shows the most used categories first, the rest on request', (
    tester,
  ) async {
    categories.stored = [
      for (var i = 0; i < 8; i++) testCategory('c$i', 'Cat $i'),
    ];
    repository.put(testTransaction('t', categoryId: 'c7'));
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    expect(find.widgetWithText(ChoiceChip, 'Cat 7'), findsOneWidget);
    expect(find.text('Cat 4'), findsNothing);
    await tapOn(tester, find.text('More'));
    await tester.enterText(field('amount'), '5');
    await tapOn(tester, find.text('Cat 4'));
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.last.categoryId, 'c4');
  });

  testWidgets('picks yesterday or any other day', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    await tester.enterText(field('amount'), '5');
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapOn(tester, find.text('Yesterday'));
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.single.date, DateTime(2026, 12, 23));

    await tapOn(tester, find.text('-RM 5.00'));
    await tapOn(tester, find.text('Other day'));
    await tapOn(tester, find.text('10'));
    await tapOn(tester, find.text('OK'));
    expect(find.text('Thu, 10 Dec 2026'), findsOneWidget);
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.single.date, DateTime(2026, 12, 10));
  });

  testWidgets('changing the type clears the category', (tester) async {
    repository.put(testTransaction('t'));
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    expect(find.text('15.50'), findsOneWidget);
    await tapOn(tester, find.text('Income').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('Choose a category'), findsOneWidget);
    expect(repository.changes, isEmpty);
  });

  testWidgets('deletes at once, and offers to undo it', (tester) async {
    repository.put(testTransaction('t'));
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Delete transaction'));
    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsOneWidget);
    await tapOn(tester, find.text('Undo'));
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsNothing);
  });

  testWidgets('a failed delete offers no undo', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..changeError = const AppFailure('No connection');
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Delete transaction'));
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsNothing);
  });

  testWidgets('a failed save keeps what was typed', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..changeError = const AppFailure('No connection');
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tester.enterText(field('amount'), '20');
    await tapOn(tester, find.text('Save'));
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
  });

  testWidgets('filters by month, text, type and category', (tester) async {
    repository
      ..put(testTransaction('a', note: 'Lunch'))
      ..put(
        testTransaction(
          'b',
          type: EntryType.income,
          categoryId: 'salary',
          amount: 300000,
        ),
      )
      ..put(testTransaction('c', amount: 700, date: DateTime(2026, 11, 3)));
    await open(tester);
    expect(find.text('+RM 3,000.00'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);

    await tapOn(tester, find.byTooltip('Previous month'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsOneWidget);

    await tapOn(tester, find.text('All time'));
    expect(find.text('-RM 7.00'), findsOneWidget);
    expect(find.text('-RM 15.50'), findsOneWidget);

    await tapOn(tester, find.text('Income'));
    expect(find.text('-RM 15.50'), findsNothing);
    await tapOn(tester, find.text('All'));

    await tapOn(tester, find.text('All categories'));
    await tapOn(tester, find.text('Salary (income)').last);
    expect(find.text('+RM 3,000.00'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);
    await tapOn(tester, find.text('Expenses'));
    expect(find.text('All categories'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'lun');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    repository.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('-RM 15.50'), findsOneWidget);
  });

  testWidgets('fits a small phone with long text', (tester) async {
    repository.put(
      testTransaction('t', amount: 100000000000, note: 'Long note ' * 40),
    );
    await openTestApp(
      tester,
      size: const Size(320, 568),
      transactions: repository,
      categories: categories,
    );
    await tapOn(tester, find.text('Transactions'));
    expect(tester.takeException(), isNull);
    await tapOn(tester, find.text('Add transaction'));
    expect(tester.takeException(), isNull);
  });
}
