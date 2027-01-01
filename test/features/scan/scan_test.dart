import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/scan/model/picture_text.dart';
import 'package:pratical/features/scan/model/scan.dart';

import '../../support/fake_picture_reader.dart';

final today = DateTime(2026, 12, 29);

/// A payment screen of Touch 'n Go with these [rows] first.
Scan read(List<String> rows) => readScan(
  textOfPicture([
    ...rows,
    'Payment Method | eWallet Balance',
    'Wallet Ref | 202612241112128001',
    'Transaction No. | 736000000000',
  ]),
  photo: false,
  today: today,
);
Scan receipt(List<String> rows) =>
    readScan(textOfPicture(rows), photo: true, today: today);

void main() {
  test('reads a payment', () {
    final payment = read([
      '12:50 | 35.20 KB/s',
      'Payment Successful',
      'RM 12.50',
      'Merchant | Kedai Contoh',
      'Date/Time | 24/12/2026 14:30:05',
    ]);
    expect(payment.kind, ScanKind.spending);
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
    expect(read(['+RM 5.00']).kind, ScanKind.received);
    expect(read(['You have received', 'RM 5.00']).kind, ScanKind.received);
    expect(read(['Reload', 'RM 50.00']).kind, ScanKind.reload);
    expect(read(['Reload', 'RM 50.00']).amount, isNull);
    expect(read(['Mobile prepaid reload', 'RM 10.00']).kind, ScanKind.spending);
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

  test('takes a total only from after the rounding', () {
    for (final label in ['Nett Total', 'Grand Total', 'Total']) {
      final paid = receipt([
        '$label | 45.02',
        'Rounding | -0.02',
        'Total | 45.00',
      ]);
      expect(paid.amount, 4500, reason: label);
      // Only the cash says what was paid, so it is offered.
      final cash = receipt([
        '$label | 45.02',
        'Rounding | -0.02',
        'Cash | 50.00',
        'Change | 5.00',
      ]);
      expect(cash.amount, isNull, reason: label);
      expect(cash.choices, [4502, 4500], reason: label);
    }
    // A total of something else, such as the tax.
    final tax = receipt([
      'Grand Total | 45.02',
      'Rounding | -0.02',
      'Tax Summary',
      'Total | 42.47',
    ]);
    expect(tax.amount, isNull);
    expect(tax.choices, [4502, 4500, 4247]);
    // Its own row is not the rounding.
    expect(
      receipt(['Total | 45.02', 'Total after rounding | 45.00']).amount,
      4500,
    );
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
    FoundText line(String text, int x, int y) => (
      text: text,
      corners: [
        turn(x, y),
        turn(x + 200, y),
        turn(x + 200, y + 40),
        turn(x, y + 40),
      ],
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

  List<(String, int?, int)> itemsOf(Scan read) => [
    for (final item in read.items) (item.name, item.quantity, item.price),
  ];

  // The lines are where ML Kit found them in a real photo of curved paper. The
  // words and numbers are made up.
  test('reads the products of a curved receipt', () {
    final file = File('test/features/scan/curved_receipt.txt');
    final read = readScan(
      [
        for (final line in file.readAsLinesSync())
          (
            text: line.split(' | ')[1],
            corners: [
              for (final corner in line.split(' | ')[0].split(' '))
                Point(
                  int.parse(corner.split(',')[0]),
                  int.parse(corner.split(',')[1]),
                ),
            ],
          ),
      ],
      photo: true,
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
    // The name of the shop is cut off, and the address is not a name.
    expect(read.note, startsWith('Desk Lamp L2 4K-Soft White 120.00\nBRAND'));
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

  test('takes the minus and the type before words in names', () {
    expect(
      read(['-RM 5.00', 'Merchant | Reload Cafe']).kind,
      ScanKind.spending,
    );
    expect(
      read(['RM 5.00', 'Transaction Type | Payment', 'Merchant | Reload Cafe'])
          .kind,
      ScanKind.spending,
    );
    expect(
      read(['RM 5.00', 'Transaction Type | Receive from Wallet']).kind,
      ScanKind.received,
    );
  });

  group('note', () {
    test('is the shop of a payment', () {
      for (final label in ['Merchant', 'Receiver', 'Transfer To']) {
        expect(read(['-RM5.00', '$label | KEDAI CONTOH']).note, 'KEDAI CONTOH');
      }
      expect(read(['-RM5.00', 'Merchant Reference No. | AB12']).note, '');
    });

    test('has both amounts of a payment abroad without a readable shop', () {
      expect(
        read(['-RM70.63', 'Merchant', 'Foreign Amount | CNY1,099.00']).note,
        'Overseas payment, CNY 1,099.00 (RM 70.63)',
      );
      expect(
        read(['-RM92.86', 'Merchant', 'Foreign Amount | JPY3,500']).note,
        'Overseas payment, JPY 3,500 (RM 92.86)',
      );
      expect(
        read(['-RM70.63', 'Merchant | CAFE', 'Foreign Amount | CNY110.00'])
            .note,
        'CAFE',
      );
    });

    test('lists the products of a receipt', () {
      final read = receipt([
        'TAX INVOICE',
        'KEDAI CONTOH SDN BHD',
        'Jalan Contoh',
        'Item | Qty | Amount',
        'Roti | 2 | 9.00',
        'Susu | 1 | 4.50',
        'Member price | -1.00',
        'Total | 12.50',
      ]);
      expect(
        read.note,
        'KEDAI CONTOH SDN BHD\n2 x Roti 9.00\nSusu 4.50\nMember price -1.00',
      );
    });

    test('says how many products do not fit', () {
      final read = receipt([
        'KEDAI CONTOH',
        'Item | Amount',
        for (var i = 0; i < 40; i++) 'Barang yang panjang $i | 1.00',
        'Total | 40.00',
      ]);
      expect(read.items, hasLength(40));
      expect(read.note.length, lessThanOrEqualTo(500));
      final lines = read.note.split('\n');
      expect(lines.last, '+ ${40 - (lines.length - 2)} more');
    });

    test('does not take an address or a heading for the shop', () {
      expect(receipt(['A-1, Ground Floor', 'Total | 5.00']).note, '');
      expect(receipt(['RECEIPT', 'Total | 5.00']).note, '');
      expect(
        receipt(['88 KEDAI CONTOH', 'Total | 5.00']).note,
        '88 KEDAI CONTOH',
      );
    });
  });

  test('knows a payment screen from a receipt', () {
    const rows = [
      'KEDAI CONTOH',
      'Date | 24/12/2026',
      'Roti | 4.50',
      'Total | 4.50',
    ];
    final digital = readScan(textOfPicture(rows), photo: false, today: today);
    expect(digital.items, hasLength(1));
    expect(digital.touchNGo, isFalse);
    expect(read(['-RM5.00']).touchNGo, isTrue);
    expect(readScan(const [], photo: false, today: today).amount, isNull);
  });

  test('chooses the money account only when one can be meant', () {
    MoneyAccount account(String name) => MoneyAccount(
      id: name,
      name: name,
      kind: MoneyAccountKind.ewallet,
      opening: 0,
      balance: 0,
    );
    final scan = read(['-RM5.00']);
    for (final name in ["Touch 'n Go", 'TNG eWallet', 'Touch n Go', 'TnG']) {
      expect(accountOf(scan, [account('Bank'), account(name)]), name);
    }
    expect(accountOf(scan, [account('Bank')]), isNull);
    expect(accountOf(scan, [account('TNG'), account('TNG card')]), isNull);
    expect(accountOf(receipt(['Total | 5.00']), [account('TNG')]), isNull);
  });
}
