import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_category_repository.dart';
import '../support/fake_overview_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeOverviewRepository overview;
  setUp(() {
    transactions = FakeTransactionRepository();
    overview = FakeOverviewRepository(transactions);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1300),
    FakeCategoryRepository? categories,
  }) => openTestApp(
    tester,
    size: size,
    transactions: transactions,
    overview: overview,
    categories: categories,
  );

  void addSamples() => transactions
    ..put(testTransaction('a', amount: 2500))
    ..put(testTransaction('b', categoryId: 'bills', amount: 7500))
    ..put(
      testTransaction(
        'c',
        type: EntryType.income,
        categoryId: 'salary',
        amount: 300000,
      ),
    );

  testWidgets('shows totals, shares and recent transactions', (tester) async {
    addSamples();
    await open(tester);
    expect(find.text('LEFT OVER'), findsOneWidget);
    expect(find.text('RM 2,900.00'), findsOneWidget);
    expect(find.text('3% of income spent'), findsOneWidget);
    expect(find.text('RM 3,000.00'), findsOneWidget);
    expect(find.text('RM 100.00'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('-RM 25.00'), findsOneWidget);
  });

  testWidgets('says so when spending exceeds income', (tester) async {
    transactions.put(testTransaction('a', amount: 2500));
    await open(tester);
    expect(find.text('OVERSPENT BY'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.textContaining('of income spent'), findsNothing);
  });

  testWidgets('updates after an edit', (tester) async {
    transactions.put(testTransaction('a', amount: 2500));
    await open(tester);
    await tapOn(tester, find.text('-RM 25.00'));
    await tester.enterText(find.byKey(const ValueKey('amount')), '40');
    await tapOn(tester, find.text('Save'));
    expect(find.text('-RM 40.00'), findsOneWidget);
    expect(find.text('RM 25.00'), findsNothing);
  });

  testWidgets('See all opens the same month without old filters', (
    tester,
  ) async {
    addSamples();
    transactions.put(
      testTransaction('nov', amount: 700, date: DateTime(2026, 11, 3)),
    );
    await open(tester);
    await tapOn(tester, find.text('Transactions'));
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);

    await tapOn(tester, find.text('Overview'));
    await tapOn(tester, find.byTooltip('Previous month'));
    await tapOn(tester, find.text('See all'));
    expect(find.text('Search notes'), findsOneWidget);
    expect(find.text('zzz'), findsNothing);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsOneWidget);
  });

  testWidgets('long category lists can be expanded', (tester) async {
    final categories = FakeCategoryRepository()
      ..stored = [for (var i = 0; i < 7; i++) testCategory('c$i', 'Cat $i')];
    for (var i = 0; i < 7; i++) {
      transactions.put(
        testTransaction('$i', categoryId: 'c$i', amount: i == 0 ? 1 : 1000 * i),
      );
    }
    await open(tester, categories: categories);
    expect(find.text('<1%'), findsNothing);
    await tapOn(tester, find.text('Show all 7'));
    expect(find.text('<1%'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    addSamples();
    overview.error = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    overview.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('LEFT OVER'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    transactions.put(testTransaction('a', amount: 100000000000));
    await open(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });
}
