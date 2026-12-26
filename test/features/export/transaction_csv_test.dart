import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/export/model/transaction_csv.dart';
import 'package:pratical/models/finance.dart';

import '../../support/fake_transaction_repository.dart';

void main() {
  String row(String note, {String name = 'Food'}) => transactionCsv(
    [testTransaction('t', note: note)],
    categoryNames: {'food': name},
    accountNames: const {},
    currency: 'MYR',
  ).split('\r\n')[1];

  test('writes a header and one row each', () {
    expect(
      transactionCsv(
        [
          testTransaction(
            'a',
            amount: 100000000005,
            note: 'Lunch',
            moneyAccountId: 'm',
          ),
          testTransaction(
            'b',
            type: EntryType.income,
            categoryId: 'gone',
            amount: 5,
          ),
        ],
        categoryNames: {'food': 'Food'},
        accountNames: {'m': '=Bank'},
        currency: 'MYR',
      ),
      'Date,Type,Category,Account,Amount (MYR),Note\r\n'
      '2026-12-24,Expense,Food,\'=Bank,1000000000.05,Lunch\r\n'
      '2026-12-24,Income,,,0.05,\r\n',
    );
  });

  test('quotes commas, quotes and line breaks', () {
    expect(row('a, "b"\nc'), endsWith(',"a, ""b""\nc"'));
  });

  test('text that looks like a formula stays text', () {
    expect(row('=1+1'), endsWith(",'=1+1"));
    expect(row(' @x'), endsWith(",' @x"));
    expect(row('-5'), endsWith(",'-5"));
    expect(row('x', name: '+Food'), contains(",'+Food,"));
    expect(row('a-b=c'), endsWith(',a-b=c'));
  });
}
