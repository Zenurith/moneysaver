import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/csv_import/model/csv_table.dart';
import 'package:pratical/features/csv_import/model/csv_values.dart';
import 'package:pratical/features/csv_import/model/import_file.dart';
import 'package:pratical/features/export/model/transaction_csv.dart';
import 'package:pratical/models/finance.dart';

import '../../support/fake_transaction_repository.dart';

void main() {
  ImportFile read(String text) =>
      ImportFile('f.csv', parseCsv(text), today: DateTime(2026, 12, 24));

  test('reads back what the app exports', () {
    final file = read(
      transactionCsv(
        [
          testTransaction('a', note: '=1+1, "x"', moneyAccountId: 'cash'),
          testTransaction('b', type: EntryType.income, categoryId: 'pay'),
        ],
        categoryNames: {'food': 'Food', 'pay': 'Salary'},
        accountNames: {'cash': 'Cash'},
        currency: 'MYR',
      ),
    );
    expect((file.exportCurrency, file.missing), ('MYR', null));
    final [first, second] = file.rows;
    expect((first.note, first.amount), ('=1+1, "x"', 1550));
    expect((first.category, first.account), ('Food', 'Cash'));
    expect(
      (first.type, first.date),
      (EntryType.expense, DateTime(2026, 12, 24)),
    );
    expect((second.type, second.problem), (EntryType.income, null));
  });

  test('finds the columns of a bank file below its first lines', () {
    final file = read(
      'Account statement\n'
      'Account number,1234\n\n'
      'Transaction Date,Transaction Type,Description,Debit,Credit,Balance\n'
      '25/11/2026,POS PURCHASE,KEDAI,"1,020.50",0.00,5.00\n'
      '26/11/2026,TRANSFER,GAJI,-,3000.00,5.00\n'
      '27/11/2026,ODD,BOTH,1,2,3\n'
      'Total,,,,,\n',
    );
    expect(file.columns, {
      CsvColumn.date: 0,
      CsvColumn.note: 2,
      CsvColumn.moneyOut: 3,
      CsvColumn.moneyIn: 4,
    });
    expect((file.split, file.missing, file.unclearDate), (true, null, null));
    final [out, into, both, total] = file.rows;
    expect((out.type, out.amount, out.line), (EntryType.expense, 102050, 5));
    expect((into.type, into.amount), (EntryType.income, 300000));
    expect(both.problem, 'Has both money in and out');
    expect((total.problem, total.text), ('No valid date', 'Total'));
  });

  test('a minus means spending, unless it is swapped', () {
    final file = read('Date,Amount\n2026-12-01,-5\n2026-12-02,7\n');
    expect((file.canSwap, file.asksType), (true, false));
    expect(file.rows.map((r) => r.type), [EntryType.expense, EntryType.income]);
    expect(file.copyWith(swapped: true).rows.map((r) => r.type), [
      EntryType.income,
      EntryType.expense,
    ]);
    expect(file.rows.first.amount, 500);
  });

  test('asks what positive amounts are', () {
    final file = read('Date,Amount\n2026-12-01,5\n');
    expect(file.missing, contains('spending or income'));
    final answered = file.copyWith(onlyType: EntryType.income);
    expect(answered.missing, isNull);
    expect(answered.rows.single.type, EntryType.income);
  });

  test('uses a type column only when it says income or spending', () {
    final clear = read('Date,Type,Amount\n2026-12-01,DR,5\n');
    expect(clear.rows.single.type, EntryType.expense);
    final kind = read('Date,Type,Amount\n2026-12-01,Card,-5\n');
    expect(kind.columns.containsKey(CsvColumn.type), isFalse);
    // Chosen by hand, it explains each row it cannot read.
    expect(
      kind.withColumn(CsvColumn.type, 1).rows.single.problem,
      contains('Not clear'),
    );
  });

  test('asks for the order of the date only when needed', () {
    final file = read('Date,Amount\n03/04/2026,-5\n');
    expect(file.unclearDate, '03/04/2026');
    expect(file.rows.single.date, DateTime(2026, 4, 3));
    expect(
      file.copyWith(chosenOrder: DateOrder.monthFirst).rows.single.date,
      DateTime(2026, 3, 4),
    );
  });

  test('explains each row with a problem', () {
    final file = read(
      'Date,Amount\n1999-12-31,-1\n2028-01-01,-1\n2026-01-01,0\n'
      '2026-01-01,abc\n2027-12-31,-1\n',
    );
    expect(file.rows.map((row) => row.problem), [
      'The date is too far away',
      'The date is too far away',
      'The amount is zero',
      'No valid amount',
      null,
    ]);
  });

  test('says what to choose when it cannot guess', () {
    var file = read('When,How much\n2026-01-01,-5\n');
    expect(file.missing, contains('date'));
    file = file.withColumn(CsvColumn.date, 0);
    expect(file.missing, contains('the amount'));
    expect(
      file.copyWith(split: true).missing,
      contains('money in or money out'),
    );
    file = file.withColumn(CsvColumn.amount, 1);
    expect(file.missing, isNull);
    expect(file.rows.single.amount, 500);
    expect(file.withColumn(CsvColumn.date, null).missing, contains('date'));
  });

  test('cuts long notes and limits the number of rows', () {
    final long = read('Date,Amount,Note\n2026-01-01,-5,${'☕' * 501}\n');
    expect(long.rows.single.note.runes, hasLength(500));
    String many(int count) => 'Date,Amount\n${'2026-01-01,-5\n' * count}';
    expect(read(many(ImportFile.maxRows)).rows, hasLength(5000));
    expect(
      () => read(many(ImportFile.maxRows + 1)),
      throwsA(isA<AppFailure>()),
    );
    expect(() => read('Date,Amount\n'), throwsA(isA<AppFailure>()));
  });
}
