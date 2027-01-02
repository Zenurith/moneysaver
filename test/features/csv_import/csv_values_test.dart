import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/csv_import/model/csv_values.dart';
import 'package:pratical/models/finance.dart';

void main() {
  test('reads dates in many forms', () {
    final day = DateTime(2026, 12, 4);
    for (final text in [
      '2026-12-04', '2026/12/4', '20261204', '04/12/2026', '4.12.26', //
      '4 Dec 2026', '04-Dec-26', '4 Dis 2026', 'Dec 4, 2026',
      'Fri, 4 Dec 2026', '04/12/2026 13:45', '2026-12-04T13:45:00',
    ]) {
      expect(parseDay(text, DateOrder.dayFirst), day, reason: text);
    }
    expect(parseDay('12/04/2026', DateOrder.monthFirst), day);
  });

  test('refuses days that do not exist', () {
    for (final text in ['31/02/2026', '2026-13-01', '4 Foo 2026', '', '4/12']) {
      expect(parseDay(text, DateOrder.dayFirst), isNull, reason: text);
    }
  });

  test('finds the order of day and month in the whole file', () {
    expect(dateOrderOf(['03/04/2026', '25/04/2026']).order, DateOrder.dayFirst);
    expect(
      dateOrderOf(['03/04/2026', '04/25/2026']).order,
      DateOrder.monthFirst,
    );
    final unclear = dateOrderOf(['05/05/2026', '03/04/2026']);
    expect((unclear.order, unclear.example), (null, '03/04/2026'));
    // Nothing to ask when both readings are the same, or the year is first.
    expect(dateOrderOf(['05/05/2026']).example, isNull);
    expect(dateOrderOf(['2026-03-04']).example, isNull);
  });

  test('reads amounts with currencies, commas and signs', () {
    for (final (text, amount) in [
      ('15.5', 1550), ('RM 1,234.50', 123450), ('1,234,567', 123456700), //
      ('-50.00', -5000), ('−50', -5000), ('(50.00)', -5000), ('50.00-', -5000),
      ('-RM50', -5000), ('RM-50', -5000), ('+50', 5000), ('50.00 MYR', 5000),
      ('50.00 DR', -5000), ('50.00CR', 5000),
      ('.50', 50), ('0.00', 0), ('RM\u00A05', 500),
    ]) {
      expect(parseSignedAmount(text), amount, reason: text);
    }
  });

  test('reads an amount only with a marker of its own currency', () {
    for (final (text, own) in [
      ('\$5', {'USD', 'SGD'}),
      ('S\$5', {'SGD'}),
      ('US\$5', {'USD'}),
      ('5 €', {'EUR'}),
      ('£5', {'GBP'}),
      ('rm 5', {'MYR'}),
      ('5 ringgit', {'MYR'}),
      ('RINGGIT 5', {'MYR'}),
      ('5ringgit', {'MYR'}),
      ('¥5', <String>{}),
      ('₹5', <String>{}),
      ('5 IDR', <String>{}),
      ('HK\$5', <String>{}),
      // One marker that is foreign is enough.
      ('RM 5 USD', <String>{}),
      ('5', {'EUR', 'GBP', 'MYR', 'SGD', 'USD'}),
    ]) {
      for (final currency in ['EUR', 'GBP', 'MYR', 'SGD', 'USD']) {
        final isOwn = own.contains(currency);
        final reason = '$text in $currency';
        expect(
          parseSignedAmount(text, currency: currency),
          isOwn ? 500 : null,
          reason: reason,
        );
        expect(
          parseForeignAmount(text, currency: currency),
          isOwn ? null : 500,
          reason: reason,
        );
      }
    }
    expect(parseForeignAmount('(USD 5.00)', currency: 'MYR'), -500);
    expect(parseForeignAmount('abc', currency: 'MYR'), isNull);
  });

  test('CR and DR are no currency', () {
    for (final (text, amount, credit) in [
      ('5.00CR', 500, true),
      ('5.00 cr.', 500, true),
      ('RM 5 CR', 500, true),
      ('5 MYRCR', 500, true),
      ('CR 5', 500, true),
      ('DR 5', -500, false),
      ('5.00 DR', -500, false),
      // A sign of its own decides.
      ('CR-5', -500, true),
      ('CR -5', -500, true),
      ('CR+5', 500, true),
      ('DR-5', -500, false),
      ('DR+5', 500, false),
      ('DR +5', 500, false),
    ]) {
      expect(parseSignedAmount(text), amount, reason: text);
      expect(isCredit(text), credit, reason: text);
    }
    expect(isCredit('5 SCR'), isFalse);
    for (final text in ['-CR 5', '(5 CR)', '(CR 5)', '-DR 5']) {
      expect(parseSignedAmount(text), -500, reason: text);
      expect(parseForeignAmount(text, currency: 'MYR'), isNull, reason: text);
    }
  });

  test('refuses what is not clearly an amount', () {
    for (final text in [
      '', '-', 'abc', '1.234', '1,23', '1.234,50', '12,34.50', '5k', //
      '1 2', '99999999999',
    ]) {
      expect(parseSignedAmount(text), isNull, reason: text);
    }
  });

  test('reads the type', () {
    expect(parseType(' Income '), EntryType.income);
    expect(parseType('DR'), EntryType.expense);
    expect(parseType('POS purchase'), isNull);
  });
}
