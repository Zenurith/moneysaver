import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/typed_transaction.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_category_repository.dart';
import '../../../support/fake_transaction_repository.dart';

MoneyAccount _account(String id, String name) => MoneyAccount(
  id: id,
  name: name,
  kind: MoneyAccountKind.bank,
  opening: 0,
  balance: 0,
);

void main() {
  // A Thursday.
  final today = DateTime(2026, 12, 24);
  final categories = [
    testCategory('food', 'Food'),
    testCategory('transport', 'Transport'),
    testCategory('pets', 'Pets'),
    testCategory('other', 'Other'),
    testCategory('salary', 'Salary', type: EntryType.income),
    testCategory('freelance', 'Freelance', type: EntryType.income),
    testCategory('otherIn', 'Other', type: EntryType.income),
  ];

  TypedTransaction read(
    String text, {
    List<Category>? among,
    List<MoneyAccount> accounts = const [],
    List<Transaction> recent = const [],
    EntryType? type,
  }) => readTransaction(
    text,
    today: today,
    categories: among ?? categories,
    accounts: accounts,
    recent: recent,
    type: type,
  );

  test('reads a whole line', () {
    final result = read(
      'lunch with Ali 12.50 yesterday cash',
      accounts: [_account('bank', 'Maybank'), _account('cash', 'Cash')],
    );
    expect(result.type, EntryType.expense);
    expect(result.amount, 1250);
    expect(result.categoryId, 'food');
    expect(result.moneyAccountId, 'cash');
    expect(result.date, DateTime(2026, 12, 23));
    expect(result.note, 'Lunch with Ali');
  });

  test('empty text says nothing', () {
    final result = read('  ');
    expect(result.type, EntryType.expense);
    expect(result.note, '');
    expect(result.severalAmounts, isFalse);
    expect([
      result.amount,
      result.categoryId,
      result.moneyAccountId,
      result.date,
    ], everyElement(isNull));
  });

  group('amount', () {
    for (final (text, amount) in [
      ('lunch 12', 1200),
      ('lunch 12.5', 1250),
      ('lunch RM12.50', 1250),
      ('lunch rm 12', 1200),
      ('12.50rm lunch', 1250),
      ('lunch 12 ringgit', 1200),
      ('rent 1,200', 120000),
      ('rent 1,234,567.89', 123456789),
      ('lunch -12', 1200),
      ('lunch 12.', 1200),
      // Which of several numbers it is.
      ('2 coffee 12.50', 1250),
      ('2 coffee RM12', 1200),
      ('99 speedmart 3.20 rm5', 500),
      ('7-eleven 12', 1200),
      ('2x coffee 12', 1200),
      ('lunch 8:30 12', 1200),
      ('lunch 8pm 12', 1200),
    ]) {
      test('"$text" is $amount', () {
        final result = read(text);
        expect(result.amount, amount);
        expect(result.severalAmounts, isFalse);
      });
    }

    for (final text in ['2 coffee 12', 'a 1.50 b 2.50', 'rm5 rm6']) {
      test('does not guess in "$text"', () {
        final result = read(text);
        expect(result.amount, isNull);
        expect(result.severalAmounts, isTrue);
      });
    }

    for (final text in [
      'lunch', 'lunch 0', '12,50', '1.234', '12-15', '3.50+2', '12k', //
      '99999999999999999999',
    ]) {
      test('finds none in "$text"', () {
        final result = read(text);
        expect(result.amount, isNull);
        expect(result.severalAmounts, isFalse);
      });
    }

    test('other numbers stay in the note', () {
      expect(read('2 coffee 12.50').note, '2 coffee');
      expect(read('2 coffee 12').note, '2 coffee 12');
    });
  });

  group('date', () {
    for (final (text, date) in [
      ('lunch 12 today', DateTime(2026, 12, 24)),
      ('lunch 12 semalam', DateTime(2026, 12, 23)),
      ('hari ini 12 lunch', DateTime(2026, 12, 24)),
      ('lunch 12 monday', DateTime(2026, 12, 21)),
      ('lunch 12 on Fri', DateTime(2026, 12, 18)),
      ('lunch 12 sunday', DateTime(2026, 12, 20)),
      ('lunch 12 hari isnin', DateTime(2026, 12, 21)),
      ('lunch 12 thursday', DateTime(2026, 12, 24)),
      ('lunch 12 last thursday', DateTime(2026, 12, 17)),
      ('lunch 12 3/12', DateTime(2026, 12, 3)),
      ('lunch 24/12 12', DateTime(2026, 12, 24)),
      ('lunch 12 25/12', DateTime(2025, 12, 25)),
      ('lunch 12 25/12/26', DateTime(2026, 12, 25)),
      ('lunch 12 1/2/2025', DateTime(2025, 2)),
      ('lunch 12 29/2', DateTime(2024, 2, 29)),
      ('lunch 12 20 dec', DateTime(2026, 12, 20)),
      ('lunch 20dec 12', DateTime(2026, 12, 20)),
      ('lunch on 3rd december 2025 12', DateTime(2025, 12, 3)),
      ('lunch 5 Ogos 12', DateTime(2026, 8, 5)),
      ('lunch 5 okt 12', DateTime(2026, 10, 5)),
      ('lunch 5 julai 12', DateTime(2026, 7, 5)),
    ]) {
      test('"$text"', () {
        final result = read(text);
        expect(result.date, date);
        expect(result.amount, 1200);
        expect(result.note, 'Lunch');
      });
    }

    for (final text in [
      'lunch 12', 'sun cream 12', 'lunch 31/2 12', 'lunch 24/13 12', //
      'marker 12', 'lunch 12 1/1/2050',
    ]) {
      test('finds none in "$text"', () {
        final result = read(text);
        expect(result.date, isNull);
        expect(result.amount, 1200);
      });
    }
  });

  group('type', () {
    test('is income after a plus, or with a word for it', () {
      final plus = read('+50 from Ali');
      expect(plus.type, EntryType.income);
      expect(plus.amount, 5000);
      expect(plus.categoryId, isNull);
      expect(plus.note, 'From Ali');
      expect(read('+RM50').type, EntryType.income);
      expect(read('gaji 3000').categoryId, 'salary');
      expect(read('bonus 3000').type, EntryType.income);
      expect(read('freelance 300').categoryId, 'freelance');
    });

    test('is an expense otherwise', () {
      expect(read('lunch + drinks 12').type, EntryType.expense);
      // Both types have a category with this name.
      expect(read('other 12').categoryId, 'other');
    });

    test('a chosen type limits the categories', () {
      final income = read('lunch 12', type: EntryType.income);
      expect(income.type, EntryType.income);
      expect(income.categoryId, isNull);
      expect(read('gaji 12', type: EntryType.expense).type, EntryType.expense);
    });
  });

  group('category', () {
    Transaction past(String id, String categoryId, String note) =>
        testTransaction(id, categoryId: categoryId, note: note);

    test('its name comes before what was chosen before', () {
      final recent = [past('a', 'transport', 'Food')];
      expect(read('food 12', recent: recent).categoryId, 'food');
      expect(read('seafood 12').categoryId, isNull);
    });

    test('the longest name wins', () {
      final among = [
        testCategory('food', 'Food'),
        testCategory('cat', 'Cat food'),
      ];
      expect(read('cat food 12', among: among).categoryId, 'cat');
    });

    test('what was chosen before comes before common words', () {
      expect(read('grab 12').categoryId, 'transport');
      final recent = [past('a', 'food', 'Grab with Ali')];
      expect(read('grab 12', recent: recent).categoryId, 'food');
    });

    test('the same note comes before single words', () {
      final recent = [
        past('a', 'food', 'Grab dinner'),
        past('b', 'food', 'Grab dinner'),
        past('c', 'transport', 'Grab to work'),
      ];
      expect(read('grab work 12', recent: recent).categoryId, 'transport');
      expect(read('grab 12', recent: recent).categoryId, 'food');
    });

    test('the most used wins, then the newest', () {
      final recent = [
        past('a', 'pets', 'Aeon'),
        past('b', 'food', 'Aeon'),
        past('c', 'food', 'Aeon'),
      ];
      expect(read('aeon 12', recent: recent).categoryId, 'food');
      expect(read('aeon 12', recent: recent.sublist(0, 2)).categoryId, 'pets');
    });

    test('small words, numbers and deleted categories teach nothing', () {
      final recent = [
        past('a', 'pets', 'With 2 for the'),
        past('b', 'gone', 'Zoo'),
      ];
      expect(read('2 zoo with 12.00', recent: recent).categoryId, isNull);
    });

    test('common words need the default category', () {
      expect(read('makan 12').categoryId, 'food');
      expect(read('minyak 50').categoryId, 'transport');
      expect(
        read('makan 12', among: [testCategory('a', 'Eating')]).categoryId,
        isNull,
      );
      // There is no Health category here.
      expect(read('doctor 50').categoryId, isNull);
    });
  });

  group('account', () {
    final accounts = [
      _account('bank', 'Maybank'),
      _account('savings', 'Maybank 2'),
      _account('cash', 'Cash'),
    ];
    test('is found by its whole name and left out of the note', () {
      final result = read('lunch 12 with maybank 2', accounts: accounts);
      expect(result.moneyAccountId, 'savings');
      expect(result.amount, 1200);
      expect(result.note, 'Lunch');
      expect(
        read('lunch maybank 12', accounts: accounts).moneyAccountId,
        'bank',
      );
      expect(read('cashew 12', accounts: accounts).moneyAccountId, isNull);
    });
  });

  test('the note drops words left hanging', () {
    expect(read('lunch for 12').note, 'Lunch');
    expect(read('lunch, 12').note, 'Lunch');
    expect(read('12').note, '');
    expect(read('午餐 12.50').note, '午餐');
    expect(read('午餐 12.50').amount, 1250);
  });
}
