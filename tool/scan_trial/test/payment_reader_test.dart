import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:scan_trial/payment_reader.dart';
import 'package:scan_trial/picture_reader.dart';
import 'package:scan_trial/trial_score.dart';

/// Every row is a line; ` | ` separates lines beside each other.
List<ReadLine> linesOf(List<String> rows) => [
  for (final (y, row) in rows.indexed)
    for (final (x, text) in row.split(' | ').indexed)
      ReadLine(text, Rect.fromLTWH(x * 500, y * 60, 400, 40)),
];
final today = DateTime(2026, 12, 29);
PaymentRead read(List<String> rows) => readPayment(linesOf(rows), today: today);
PaymentRead receipt(List<String> rows) =>
    readReceipt(linesOf(rows), today: today);

void main() {
  test('reads a payment', () {
    final payment = read([
      '12:50 | 35.20 KB/s',
      'Payment Successful',
      'RM 12.50',
      'Merchant | Kedai Contoh',
      'Date/Time | 24/12/2026 14:30:05',
      'Wallet Ref | 202612241112128001',
    ]);
    expect(payment.kind, PaymentKind.spending);
    expect(payment.amount, 1250);
    expect(payment.date, DateTime(2026, 12, 24));
  });

  test('reads signs, thousands and the same amount twice', () {
    expect(read(['-RM1,234.50', 'Amount | RM 1,234.50']).amount, 123450);
    expect(read(['RM -8.00']).amount, 800);
  });

  test('reads the amount beside the points it earned', () {
    for (final points in ['+12 points', 'O points', '+1,250 points']) {
      final payment = read([
        '< Details | Split',
        '-RM12.50 | $points',
        'Transaction Type | Payment',
        'Merchant | KEDAI CONTOH',
        'Payment Method | eWallet Balance',
        'Date/Time | 24/12/2026 14:30:05',
        'Status | Successful',
      ]);
      expect(payment.amount, 1250, reason: points);
      expect(payment.date, DateTime(2026, 12, 24));
    }
    expect(read(['RM 9.90', 'Points balance | RM 3.00']).amount, 990);
  });

  test('takes the ringgit of a payment abroad', () {
    final payment = read([
      '-RM70.63 | +70 points',
      'Foreign Amount | CNY110.00',
      'Exchange Rates | 1 MYR = 1.55741186 CNY',
    ]);
    expect(payment.amount, 7063);
  });

  test('prefers the total and leaves out other labelled amounts', () {
    expect(read(['Item | RM 15.00', 'Total | RM 13.00']).amount, 1300);
    expect(read(['RM 9.90', 'Balance | RM 100.00']).amount, 990);
    expect(read(['RM 9.90', 'Wallet balance', 'RM 100.00']).amount, 990);
  });

  test('offers amounts that are unclear', () {
    final two = read(['RM 9.90', 'RM 4.00']);
    expect(two.amount, isNull);
    expect(two.choices, [990, 400]);
    // The point may have been lost.
    expect(read(['RM1250']).amount, isNull);
    expect(read(['RM1250']).choices, [125000]);
    // No currency.
    expect(read(['12.50']).amount, isNull);
    expect(read(['12.50']).choices, [1250]);
  });

  test('takes nothing from times, dates and references', () {
    final payment = read(['12.50 PM', '24.12.2026', 'Ref 20261224.1234']);
    expect(payment.amount, isNull);
    expect(payment.choices, isEmpty);
  });

  test('recognises money received and reloads', () {
    expect(read(['+RM 5.00']).kind, PaymentKind.received);
    expect(read(['You have received', 'RM 5.00']).kind, PaymentKind.received);
    expect(read(['Reload', 'RM 50.00']).kind, PaymentKind.reload);
    expect(read(['Reload', 'RM 50.00']).amount, isNull);
    expect(
      read(['Mobile prepaid reload', 'RM 10.00']).kind,
      PaymentKind.spending,
    );
  });

  test('reads dates in several forms', () {
    for (final text in [
      '24/12/2026',
      '24-12-2026 14:30',
      '24/12/202614:30:05',
      '2026-12-24 14:30',
      '24 Dec 2026, 2:30 PM',
      '24 Disember 2026',
      'Dec 24, 2026',
    ]) {
      expect(read([text]).date, DateTime(2026, 12, 24), reason: text);
    }
  });

  test('leaves out days that cannot be right or are unclear', () {
    expect(read(['31/02/2026']).date, isNull);
    expect(read(['30/12/2026']).date, isNull);
    expect(read(['23/12/2026', '24/12/2026']).date, isNull);
    expect(
      read(['Promo from 01/12/2026', 'RM 5.00', 'Date | 24/12/2026']).date,
      DateTime(2026, 12, 24),
    );
  });

  test('reads the total of a receipt', () {
    final read = receipt([
      'KEDAI CONTOH SDN BHD',
      '24/12/26 | 14:30',
      'Roti | 4.50',
      'Susu | 7.99',
      'Subtotal | 12.49',
      'SST 6% | 0.00',
      'Total (incl. SST) | 12.49',
      'Rounding | 0.01',
      'Total Payable | 12.50',
      'Cash | 20.00',
      'Change | 7.50',
    ]);
    expect(read.amount, 1250);
    expect(read.date, DateTime(2026, 12, 24));
    expect(receipt(['JUMLAH | RM 8.00', 'TUNAI | 10.00']).amount, 800);
    expect(receipt(['Total (incl. 6% SST) | 12.49']).amount, 1249);
  });

  test('offers amounts of a receipt that are unclear', () {
    // Before the rounding.
    expect(receipt(['Total | 12.49', 'Rounding | 0.01']).amount, isNull);
    expect(receipt(['Total | 12.49', 'Rounding | 0.00']).amount, 1249);
    // No total.
    final items = receipt(['Roti | 4.50', 'Susu | 7.99']);
    expect(items.amount, isNull);
    expect(items.choices, [799, 450]);
    // A point or digit may have been lost.
    expect(receipt(['Total | RM1250']).amount, isNull);
    expect(receipt(['Total | 1 2.50']).amount, isNull);
    expect(receipt(['Total | 9.00', 'Total | 12.00']).choices, [1200, 900]);
    expect(receipt(['Total Qty | 3.00']).choices, isEmpty);
    expect(receipt(['Total Excl. SST | 9.00']).amount, isNull);
  });

  test('leaves out a short date that may start with the year', () {
    expect(receipt(['26/12/24']).date, isNull);
    expect(receipt(['24.12.26']).date, DateTime(2026, 12, 24));
  });

  test('straightens a photo taken at an angle', () {
    Point<int> turn(num x, num y) => Point(
      (x * cos(.2) - y * sin(.2)).round(),
      (x * sin(.2) + y * cos(.2)).round(),
    );
    (String, List<Point<int>>) line(String text, int x, int y) => (
      text,
      [turn(x, y), turn(x + 200, y), turn(x + 200, y + 40), turn(x, y + 40)],
    );
    final lines = straightened([
      line('Total', 0, 0),
      line('12.50', 800, 0),
      line('Cash', 0, 60),
      line('20.00', 800, 60),
    ]);
    expect(rowsOf(lines), ['Total  12.50', 'Cash  20.00']);
    expect(straightened([]), isEmpty);
  });

  List<(String, int?, int)> itemsOf(PaymentRead read) => [
    for (final item in read.items) (item.name, item.quantity, item.price),
  ];

  // The lines are where ML Kit found them in a real photo of curved paper. The
  // words and numbers are made up.
  test('reads the products of a curved receipt', () {
    final read = readReceipt(
      straightened([
        for (final line in File('test/curved_receipt.txt').readAsLinesSync())
          (
            line.split(' | ')[1],
            [
              for (final corner in line.split(' | ')[0].split(' '))
                Point(
                  int.parse(corner.split(',')[0]),
                  int.parse(corner.split(',')[1]),
                ),
            ],
          ),
      ]),
      today: today,
    );
    expect(itemsOf(read), [
      ('Desk Lamp L2 4K-Soft White', 1, 12000),
      ('BRAND x Another ONE:RED3-With Cable', null, 8000),
      ('Wooden Spoon Set 12-in-1', 1, 1500),
      ('ABC Large Glass Tray Wave Black', 1, 4500),
    ]);
    expect(read.itemsAddUp, isTrue);
    // It has no label.
    expect(read.amount, 26000);
    expect(read.date, DateTime(2026, 12, 20));
  });

  test('reads products with the price on the next line', () {
    final read = receipt([
      'KEDAI CONTOH',
      'Jalan Contoh',
      'Roti Putih',
      '2 x 4.50 | 9.00',
      'Susu',
      '1 x 9.00 | 9.00',
      'Total | 18.00',
    ]);
    expect(itemsOf(read), [('Roti Putih', 2, 900), ('Susu', 1, 900)]);
    expect(read.itemsAddUp, isTrue);
    expect(read.amount, 1800);
  });

  test('reads products with quantities, codes and discounts', () {
    final read = receipt([
      'Item | Qty | Amount',
      '9551234567890 Milo 3in1 | 2 | 31.00',
      '3 x Roti | 6.00',
      'Member price | -2.00',
      'Total | 35.00',
    ]);
    expect(itemsOf(read), [
      ('Milo 3in1', 2, 3100),
      ('Roti', 3, 600),
      ('Member price', null, -200),
    ]);
    expect(read.itemsAddUp, isTrue);
  });

  test('says when the products do not add up', () {
    final read = receipt(['Roti | 4.50', 'Total | 12.50']);
    expect(read.items, hasLength(1));
    expect(read.itemsAddUp, isFalse);
    expect(receipt(['Total | 12.50']).itemsAddUp, isFalse);
  });

  test('takes a total without a label only when it is confirmed', () {
    // By the card, also after rounding.
    expect(
      receipt([
        'Roti | 4.49',
        'Subtotal | 4.49',
        'Rounding | 0.01',
        'RM 4.50',
        'Credit Card: 4.50',
      ]).amount,
      450,
    );
    // By the products.
    expect(receipt(['Roti | 4.50', 'Subtotal | 4.50', 'RM 4.50']).amount, 450);
    // Not at all.
    expect(
      receipt(['Roti | 4.49', 'Subtotal | 4.49', 'RM 4.50']).amount,
      isNull,
    );
  });

  test('scores the trial', () {
    TrialScore score(int right, int incomplete, [int wrong = 0]) => TrialScore([
      for (var i = 0; i < right; i++) Outcome.right,
      for (var i = 0; i < incomplete; i++) Outcome.incomplete,
      for (var i = 0; i < wrong; i++) Outcome.wrongAmount,
    ]);
    expect(score(16, 4).passed, isTrue);
    expect(score(15, 5).passed, isFalse);
    expect(score(19, 0, 1).passed, isFalse);
    expect(score(16, 0).passed, isFalse);
    final saved = score(3, 2, 1);
    expect(TrialScore.parse(saved.text).outcomes, saved.outcomes);
    expect(TrialScore.parse('').outcomes, isEmpty);
  });
}
