import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_deleted_transaction_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeDeletedTransactionRepository deleted;
  setUp(() {
    transactions = FakeTransactionRepository();
    deleted = FakeDeletedTransactionRepository(transactions);
  });

  void put(String id, int amount, {String note = ''}) =>
      transactions.deleted[id] = testTransaction(
        id,
        amount: amount,
        note: note,
      );

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1200),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      deleted: deleted,
    );
    await tapOn(tester, find.text('Settings'));
    await scrollTo(tester, find.text('Recently deleted'));
    await tapOn(tester, find.text('Recently deleted'));
  }

  testWidgets('restores a transaction', (tester) async {
    put('a', 1000);
    put('b', 2000, note: 'Lunch');
    await open(tester);
    expect(find.textContaining('30 days left'), findsNWidgets(2));
    // The latest comes first.
    await tapOn(tester, find.text('Restore').first);
    expect(find.textContaining('Lunch'), findsNothing);
    expect(transactions.stored.keys, ['b']);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Transactions'));
    expect(find.text('-RM 20.00'), findsOneWidget);
  });

  testWidgets('asks before deleting for good', (tester) async {
    put('a', 1000);
    put('b', 2000);
    put('c', 3000);
    await open(tester);
    await tapOn(tester, find.text('Delete for good').first);
    await tapOn(tester, find.text('Cancel'));
    expect(transactions.deleted, hasLength(3));
    await tapOn(tester, find.text('Delete for good').first);
    await tapOn(tester, find.text('Delete'));
    expect(find.text('-RM 30.00'), findsNothing);
    await tapOn(tester, find.byTooltip('Delete all for good'));
    await tapOn(tester, find.text('Delete all'));
    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.byTooltip('Delete all for good'), findsNothing);
    expect(transactions.stored, isEmpty);
  });

  testWidgets('shows why something failed', (tester) async {
    put('a', 1000);
    deleted.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    deleted.loadError = null;
    await tapOn(tester, find.text('Try again'));
    deleted.changeError = const AppFailure('Too late');
    await tapOn(tester, find.text('Restore'));
    expect(find.text('Too late'), findsOneWidget);
    expect(find.text('-RM 10.00'), findsOneWidget);
  });

  group('the undo button', () {
    Future<void> delete(WidgetTester tester) async {
      transactions.put(testTransaction('t'));
      await openTestApp(
        tester,
        size: const Size(360, 1200),
        transactions: transactions,
        deleted: deleted,
      );
      await tapOn(tester, find.text('Transactions'));
      await tapOn(tester, find.text('-RM 15.50'));
      await tapOn(tester, find.text('Delete transaction'));
    }

    testWidgets('goes away after a few seconds', (tester) async {
      await delete(tester);
      expect(find.text('Undo'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
      expect(transactions.deleted, hasLength(1));
    });

    testWidgets('says why it did not work', (tester) async {
      await delete(tester);
      deleted.changeError = const AppFailure('No connection');
      await tapOn(tester, find.text('Undo'));
      expect(find.text('No connection'), findsOneWidget);
    });

    testWidgets('does not outlive the session', (tester) async {
      await delete(tester);
      await tapOn(tester, find.text('Settings'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Undo'), findsNothing);
    });
  });

  testWidgets('fits a small phone with large text', (tester) async {
    put('a', 100000000000, note: 'A long note that does not fit on one line');
    await open(tester, size: const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Restore'));
    expect(tester.takeException(), isNull);
  });
}
