import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/views/csv_columns_view.dart';

import '../support/fake_file_opener.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

const _bank =
    'Date,Description,Debit,Credit\n'
    '03/11/2026,KEDAI KOPI,5.00,\n'
    '04/11/2026,KEDAI KOPI,6.00,\n'
    '05/11/2026,GAJI,,3000.00\n'
    '06/11/2026,TO SAVINGS,100.00,\n'
    'Total,,111.00,3000.00\n';

void main() {
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository accounts;
  late FakeFileOpener opener;
  setUp(() {
    transactions = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(transactions);
    opener = FakeFileOpener()..text = _bank;
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1800),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      moneyAccounts: accounts,
      opener: opener,
    );
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Import transactions'));
  }

  Future<void> choose(WidgetTester tester, String key, String value) async {
    await tapOn(tester, find.byKey(ValueKey(key)));
    await tapOn(tester, find.text(value).last);
  }

  testWidgets('imports a bank file and undoes it', (tester) async {
    accounts.put('Bank', opening: 100000);
    transactions.put(
      testTransaction(
        'known',
        amount: 500,
        date: DateTime(2026, 11, 3),
        note: 'KEDAI KOPI',
      ),
    );
    await open(tester);
    await tapOn(tester, find.text('Choose a file'));

    // The columns are found, but the order of the dates is not clear.
    expect(find.text('What day is 03/11/2026?'), findsOneWidget);
    expect(find.text('Tue, 3 Nov 2026'), findsOneWidget);
    expect(find.text('Wed, 11 Mar 2026'), findsOneWidget);
    expect(find.byType(CsvRowTile), findsNWidgets(3));
    await tapOn(tester, find.text('Continue'));

    expect(
      find.text('RM 106.00 spending and RM 3,000.00 income'),
      findsOneWidget,
    );
    expect(find.text('Ready (3)'), findsOneWidget);
    expect(find.textContaining('Choose a category for the'), findsOneWidget);
    await choose(tester, 'fallback income', 'Salary');
    await choose(tester, 'fallback expense', 'bills');
    await choose(tester, 'import account', 'Bank');
    expect(
      find.text('Bank goes from RM 1,000.00 to RM 3,894.00.'),
      findsOneWidget,
    );

    // Money moved to savings is no spending.
    await tapOn(tester, find.byType(Checkbox).last);
    expect(find.text('Import 2 transactions'), findsOneWidget);

    // One category for both coffees, also the one the app knows already.
    await tapOn(tester, find.text('KEDAI KOPI'));
    expect(find.text('Also for the other row with this note'), findsOneWidget);
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Already in the app (1)'));
    expect(find.textContaining('Food'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await tapOn(tester, find.text('With a problem (1)'));
    expect(find.text('Line 6: No valid date'), findsOneWidget);

    await tapOn(tester, find.text('Import 2 transactions'));
    expect(find.text('2 transactions imported'), findsOneWidget);
    expect(transactions.stored, hasLength(3));
    expect(transactions.stored.values.skip(1).map((t) => t.categoryId), [
      'food',
      'salary',
    ]);

    await tapOn(tester, find.text('Undo'));
    expect(find.textContaining('including any you changed'), findsOneWidget);
    await tapOn(tester, find.text('Undo import'));
    expect(find.text('Past imports'), findsNothing);
    expect(transactions.stored.keys, ['known']);
  });

  testWidgets('new categories from an export show up in the app', (
    tester,
  ) async {
    opener.text =
        'Date,Type,Category,Account,Amount (MYR),Note\n'
        '2026-12-01,Expense,Pets,,5.00,Cat\n';
    await open(tester);
    await tapOn(tester, find.text('Choose a file'));
    expect(find.text('Add new: Pets'), findsOneWidget);
    await tapOn(tester, find.text('Import 1 transaction'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Categories'));
    expect(find.text('Pets'), findsOneWidget);
  });

  testWidgets('going back leaves one step at a time', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Choose a file'));
    await tapOn(tester, find.text('Continue'));
    expect(find.text('Check the transactions'), findsOneWidget);
    for (final title in ['Check the columns', 'Import transactions']) {
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Export transactions'), findsOneWidget);
    expect(transactions.stored, isEmpty);
  });

  testWidgets('columns can be chosen by hand', (tester) async {
    opener.text = 'When,What,How much\n2026-12-01,Kopi,5.00\n';
    await open(tester);
    await tapOn(tester, find.text('Choose a file'));
    expect(find.text('Choose the column with the date'), findsOneWidget);
    await choose(tester, 'column date', 'When');
    await tapOn(tester, find.text('One amount'));
    await choose(tester, 'column amount', 'How much');
    await choose(tester, 'column note', 'What');
    await tapOn(tester, find.text('Income'));
    expect(find.textContaining('+RM 5.00'), findsOneWidget);
    await tapOn(tester, find.text('Continue'));
    expect(find.text('RM 5.00 income'), findsOneWidget);
  });

  testWidgets('explains a file it cannot use', (tester) async {
    opener.text = '%PDF-1.7';
    await open(tester);
    await tapOn(tester, find.text('Choose a file'));
    expect(find.textContaining('This is a PDF'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text and many rows', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    accounts.put('An account with quite a long name');
    opener
      ..name = 'a_very_long_file_name_from_a_bank_2026_12_24.csv'
      ..text =
          'Date,Description,Amount,Category,Account\n'
          '${'25/11/2026,A long description of a payment,"-1,000,000.00",'
                  'A category that is quite long,Somewhere else\n' * 3000}';
    await open(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Choose a file'));
    await tapOn(tester, find.text('Choose a file'));
    expect(tester.takeException(), isNull);
    await scrollTo(tester, find.text('Continue'));
    await tapOn(tester, find.text('Continue'));
    expect(tester.takeException(), isNull);
    await scrollTo(tester, find.text('Tap a row to change its category.'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byType(CsvRowTile), findsWidgets);
    expect(tester.takeException(), isNull);
    expect(find.byType(CsvRowTile).evaluate().length, lessThan(20));
  });
}
