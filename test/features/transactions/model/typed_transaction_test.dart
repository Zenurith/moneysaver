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
    String currency = 'MYR',
    EntryType? type,
  }) => readTransaction(
    text,
    today: today,
    categories: among ?? categories,
    accounts: accounts,
    recent: recent,
    currency: currency,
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

  group('currency', () {
    for (final (currency, text) in [
      ('MYR', 'lunch \$12'),
      ('MYR', 'lunch USD 12'),
      ('MYR', 'lunch usd 12.50'),
      ('MYR', 'lunch 12 USD'),
      ('MYR', 'lunch US\$12'),
      ('MYR', 'lunch S\$12'),
      ('MYR', 'lunch €12'),
      ('MYR', 'lunch £12'),
      ('MYR', 'lunch ¥12'),
      ('USD', 'lunch RM12'),
      ('USD', 'lunch 12 ringgit'),
      ('USD', 'lunch S\$12'),
      ('SGD', 'lunch US\$12'),
      ('EUR', 'lunch \$12'),
      ('GBP', 'lunch \$12'),
      ('GBP', 'lunch €12'),
    ]) {
      test('"$text" is no amount in $currency', () {
        expect(read(text, currency: currency).amount, isNull);
      });
    }

    for (final (currency, text) in [
      ('USD', 'lunch \$12'),
      ('USD', 'lunch US\$12'),
      ('USD', 'lunch USD 12'),
      ('SGD', 'lunch \$12'),
      ('SGD', 'lunch S\$12'),
      ('EUR', 'lunch €12'),
      ('GBP', 'lunch £12'),
      // Three letters are not always a currency.
      ('MYR', 'kfc 12'),
    ]) {
      test('"$text" is an amount in $currency', () {
        expect(read(text, currency: currency).amount, 1200);
      });
    }
  });

  group('a currency between two numbers', () {
    for (final (currency, text, amount) in [
      // It belongs to the number after it, as money is usually written.
      ('MYR', 'kopi 3 rm 9.60', 960),
      ('MYR', 'kopi 3 rm 9.60 kedai ali', 960),
      ('MYR', 'kopi 3 rm 9.60 semalam', 960),
      ('MYR', 'teh 2 RM 5', 500),
      ('MYR', 'kasut size 42 rm 120', 12000),
      ('MYR', 'kasut size 7.5 rm 120', 12000),
      ('MYR', 'kopi 3 myr 9.60', 960),
      ('USD', 'shoes 42 \$ 120', 12000),
      // The spaces tell.
      ('MYR', 'kopi 3 rm9.60', 960),
      ('MYR', '12rm 3 kopi', 1200),
      // Ringgit is only said after an amount.
      ('MYR', 'lunch 12 ringgit 3 orang', 1200),
    ]) {
      test('"$text" is $amount in $currency', () {
        final result = read(text, currency: currency);
        expect(result.amount, amount);
        expect(result.severalAmounts, isFalse);
      });
    }

    for (final text in [
      '12 rm 3 kopi', '12.50 rm 2 kopi', 'petrol 12.50 rm 25', //
      '9.60 rm 3.20', '12 rm 50 rm', 'rm 3 rm 9.60',
    ]) {
      test('does not guess in "$text"', () {
        final result = read(text);
        expect(result.amount, isNull);
        expect(result.severalAmounts, isTrue);
      });
    }

    test('beside a foreign amount is not guessed either', () {
      expect(read('kopi 2 RM 10 USD 3').amount, isNull);
    });

    test('leaves the quantity in the note', () {
      expect(read('kopi 3 rm 9.60').note, 'Kopi 3');
      expect(read('12rm 3 kopi').note, '3 kopi');
    });
  });

  group('a line with a foreign amount', () {
    for (final (currency, text, amount) in [
      ('MYR', 'hotel \$12 RM50', 5000),
      ('MYR', 'hotel \$12 RM 50', 5000),
      ('MYR', 'hotel USD 12 RM 50', 5000),
      ('MYR', 'hotel RM 50 USD 12', 5000),
      ('MYR', 'hotel 50 RM 12 USD', 5000),
      ('MYR', 'hotel 12 USD 50 RM', 5000),
      ('MYR', 'hotel (US\$12) 50 ringgit', 5000),
      ('SGD', 'hotel 12 USD \$50', 5000),
      ('SGD', 'hotel US\$12 S\$50', 5000),
      // The nearer of two markers decides, except a bare dollar sign.
      ('MYR', 'angpow CNY RM50', 5000),
      ('MYR', 'dinner cny rm 200', 20000),
      ('MYR', 'angpow RM CNY 50', null),
      ('SGD', 'hotel USD S\$12', 1200),
      ('USD', 'hotel USD \$12', 1200),
      ('USD', 'hotel SGD \$12', null),
      ('MYR', 'baju cny 120', null),
      // Names of currencies.
      ('MYR', 'hotel 500 baht', null),
      ('MYR', 'lunch 12 dollars', null),
      ('MYR', 'hotel 500 baht rm 65', 6500),
      ('USD', 'lunch 12 dollars', 1200),
      ('SGD', 'lunch 12 dollars', 1200),
      ('EUR', 'lunch 12 euros', 1200),
      ('USD', 'lunch 12 euro', null),
      // Its own number is not used, nor another one without a currency.
      ('SGD', 'hotel USD \$12', null),
      ('SGD', '2 RM nights USD \$12', null),
      ('MYR', '2 nights \$12', null),
      ('MYR', '2 nights 12USD', null),
      ('MYR', 'lunch\$12', null),
      ('MYR', '2 nights \$12/night', null),
      ('MYR', 'lunch \$12.50 20.50', null),
      // The marker could belong to either number.
      ('MYR', 'iphone 15 USD 12', null),
      ('MYR', 'iphone 15 USD 12 RM 50', null),
    ]) {
      test('"$text" is $amount in $currency', () {
        expect(read(text, currency: currency).amount, amount);
      });
    }

    test('says so only when there is no amount', () {
      for (final (text, foreign) in [
        ('lunch \$12', true),
        ('2 nights USD 12', true),
        ('hotel \$12 RM50', false),
        ('\$3 rm5 rm6', false),
        ('lunch 12', false),
        ('lunch usd', false),
        ('2 coffee 12', false),
      ]) {
        expect(read(text).foreignAmount, foreign, reason: text);
      }
    });

    test('keeps the foreign text in the note', () {
      expect(read('lunch \$12').note, 'Lunch \$12');
      expect(read('hotel \$12 RM50').note, 'Hotel \$12');
      expect(read('hotel 12 USD 50 RM').note, 'Hotel 12 USD');
    });

    test('words that could be a currency are no marker', () {
      for (final text in ['try 12', '12 top', 'farm 12', 'php12 12']) {
        final amount = read(text).amount;
        expect(amount, text.startsWith('php') ? isNull : 1200, reason: text);
      }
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
