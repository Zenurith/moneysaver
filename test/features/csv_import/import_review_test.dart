import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/csv_import/model/csv_table.dart';
import 'package:pratical/features/csv_import/model/import_file.dart';
import 'package:pratical/features/csv_import/model/import_review.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/models/finance.dart';

import '../../support/fake_category_repository.dart';
import '../../support/fake_transaction_repository.dart';

void main() {
  const food = (type: EntryType.expense, key: 'food');
  ImportReview review(String rows, [List<Transaction> existing = const []]) =>
      ImportReview(
        ImportFile(
          'f.csv',
          parseCsv('Date,Amount,Note,Category,Account\n$rows'),
          today: DateTime(2026, 12, 24),
        ).rows,
        existing: existing,
        categories: FakeCategoryRepository().stored,
        accounts: const [
          MoneyAccount(
            id: 'cash',
            name: 'Cash',
            kind: MoneyAccountKind.cash,
            opening: 0,
            balance: 10000,
          ),
          MoneyAccount(
            id: 'bank',
            name: 'Bank',
            kind: MoneyAccountKind.bank,
            opening: 0,
            balance: 0,
          ),
        ],
      );

  test('one transaction makes only one equal row a duplicate', () {
    final result = review(
      '2026-12-24,-5,Kopi,Food,\n2026-12-24,-5,Kopi,Food,\n'
      '2026-12-24,-5,Teh,Food,\nbad,-5,,,\n',
      [testTransaction('t', amount: 500, note: 'Kopi ')],
    );
    expect(result.duplicates, {0});
    expect(result.included, {1, 2});
    expect(result.fresh, [1, 2]);
    expect(result.problems, [3]);
    expect(result.items, hasLength(2));
  });

  test('matches category names by type, and asks about the others', () {
    final result = review(
      '2026-12-01,-1,,FOOD,\n2026-12-01,-1,,Pets,\n2026-12-01,-1,, pets,\n'
      '2026-12-01,1,,Food,\n',
    );
    expect(result.choiceOf(0), (id: 'food', newName: null));
    expect(result.named, {
      (type: EntryType.expense, key: 'pets'): (id: null, newName: 'Pets'),
      (type: EntryType.income, key: 'food'): (id: null, newName: 'Food'),
    });
    expect(result.categoryLabel(1), 'Pets (new)');
    expect(result.named.containsKey(food), isFalse);
    final chosen = result.copyWith(
      named: {
        ...result.named,
        (type: EntryType.expense, key: 'pets'): (id: 'bills', newName: null),
      },
    );
    expect(chosen.items.map((item) => item.categoryId), [
      'food',
      'bills',
      'bills',
      null,
    ]);
    expect(ImportReview.newCategoryName('x' * 50), hasLength(40));
  });

  test('needs a category for rows without one', () {
    var result = review(
      '2026-12-01,-1,A,,\n2026-12-01,-2,A,,\n2026-12-01,3,A,,\n',
    );
    expect(result.withoutCategory, {EntryType.expense, EntryType.income});
    expect(result.invalid, contains('category'));
    result = result.copyWith(fallback: {EntryType.income: 'salary'});
    expect(result.sameNote(0), [0, 1], reason: 'income has other categories');
    result = result.copyWith(
      byRow: {
        for (final i in result.sameNote(0)) i: (id: 'food', newName: null),
      },
    );
    expect(result.invalid, isNull);
    expect(result.withoutCategory, {EntryType.income});
    expect(result.copyWith(included: {}).invalid, contains('at least one'));
  });

  test('shows how balances change', () {
    var result = review(
      '2026-12-01,-30,,Food,cash\n2026-12-01,50,,Salary,Wallet\n',
    );
    expect(result.balances, isEmpty);
    expect(result.namesAccounts, isTrue);
    expect(result.unknownAccounts, {'Wallet'});
    result = result.copyWith(accountId: () => 'bank');
    expect(result.balances.single.$2, 2000);
    result = result.copyWith(fileAccounts: true);
    expect(
      {for (final (account, balance) in result.balances) account.id: balance},
      {'cash': 7000, 'bank': 5000},
    );
    result = result.copyWith(accountId: () => null, included: {1});
    expect(result.balances, isEmpty);
  });
}
