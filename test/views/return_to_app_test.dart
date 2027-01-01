import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_budget_repository.dart';
import '../support/fake_overview_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

/// What the app shows after it was left open in the background.
void main() {
  late FakeTransactionRepository server;
  late FakeBudgetRepository budgets;
  late FakeOverviewRepository overview;
  late DateTime now;
  setUp(() {
    server = FakeTransactionRepository()
      ..put(testTransaction('lunch', amount: 1200, note: 'Lunch'));
    budgets = FakeBudgetRepository(server)..put('all', limit: 100000);
    overview = FakeOverviewRepository(server);
    now = DateTime(2026, 12, 31, 22);
  });

  Future<void> open(WidgetTester tester) => openTestApp(
    tester,
    size: const Size(360, 1000),
    transactions: server,
    budgets: budgets,
    overview: overview,
    now: () => now,
  );

  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('shows what was spent on another device', (tester) async {
    await open(tester);
    server.put(testTransaction('taxi', amount: 3000, note: 'Taxi'));
    await leaveAndReturn(tester);
    expect(find.textContaining('42.00'), findsWidgets);
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('-RM 30.00'), findsOneWidget);
    await tapOn(tester, find.text('Budgets'));
    expect(find.textContaining('42.00'), findsWidgets);
  });

  testWidgets('moves every tab to the new month', (tester) async {
    budgets.put('january', limit: 50000, month: DateTime(2027));
    server.put(
      testTransaction(
        'bus',
        amount: 250,
        date: DateTime(2027, 1, 1),
        note: 'Bus',
      ),
    );
    await open(tester);
    expect(find.text('December 2026'), findsOneWidget);
    now = DateTime(2027, 1, 1, 8);
    await leaveAndReturn(tester);
    for (final tab in ['Overview', 'Transactions', 'Budgets']) {
      await tapOn(tester, find.text(tab).last);
      expect(find.text('January 2027'), findsOneWidget, reason: tab);
      expect(find.text('December 2026'), findsNothing, reason: tab);
    }
  });

  testWidgets('keeps a month the user chose', (tester) async {
    await open(tester);
    await tapOn(tester, find.byTooltip('Previous month'));
    expect(find.text('November 2026'), findsOneWidget);
    now = DateTime(2027, 1, 1, 8);
    await leaveAndReturn(tester);
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('saves an open budget in the month it was started for', (
    tester,
  ) async {
    await open(tester);
    await tapOn(tester, find.text('Budgets'));
    await tapOn(tester, find.text('Add budget'));
    await tester.enterText(find.byKey(const ValueKey('limit')), '200');
    now = DateTime(2027, 1, 1, 8);
    await leaveAndReturn(tester);
    expect(find.text('December 2026'), findsOneWidget);
    await tapOn(tester, find.byType(DropdownButtonFormField<String>));
    await tapOn(tester, find.text('Food').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('New budget'), findsNothing);
    final saved = budgets.stored.values.singleWhere(
      (budget) => budget.limit == 20000,
    );
    expect(saved.month, DateTime(2026, 12));
  });

  testWidgets('keeps the figures when they cannot load again', (tester) async {
    await open(tester);
    server.loadError = 'No connection';
    overview.error = 'No connection';
    await leaveAndReturn(tester);
    expect(find.textContaining('12.00'), findsWidgets);
    expect(find.text('No connection'), findsOneWidget);
  });
}
