import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/models/finance.dart';
import 'package:pratical/models/ids.dart';

void main() {
  test('minorUnits parses valid amounts exactly', () {
    expect(minorUnits('15.50'), 1550);
    expect(minorUnits('15.5'), 1550);
    expect(minorUnits(' 15 '), 1500);
    expect(minorUnits('0.01'), 1);
    expect(minorUnits('19.99'), 1999);
    expect(minorUnits('1000000000.00'), 100000000000);
  });

  for (final input in [
    '', 'abc', '0', '0.00', '-5', '1.234', '1.', '.5', '1,000', //
    '1000000000.01', '1000000001', '99999999999999999999999',
  ]) {
    test('minorUnits rejects "$input"', () => expect(minorUnits(input), null));
  }

  test('money formats minor units', () {
    expect(money(1550, 'MYR'), 'RM 15.50');
    expect(money(123456789, 'USD'), 'USD 1,234,567.89');
    expect(money(0, 'MYR'), 'RM 0.00');
    expect(money(-550, 'MYR'), '-RM 5.50');
  });

  test('amountInput round-trips through minorUnits', () {
    for (final amount in [1, 5, 99, 100, 1550, 100000000000]) {
      expect(minorUnits(amountInput(amount)), amount);
    }
    expect(amountInput(1505), '15.05');
  });

  test('labels are readable', () {
    expect(monthLabel(DateTime(2026, 12)), 'December 2026');
    expect(dayLabel(DateTime(2026, 12, 24)), 'Thu, 24 Dec 2026');
  });

  test('new ids are valid and different', () {
    final id = newUuid();
    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(newUuid(), isNot(id));
  });

  test('dates are zero padded', () {
    expect(dateOf(DateTime(2026, 1, 5)), '2026-01-05');
    expect(periodOf(DateTime(2026, 1, 31)), '2026-01');
  });
}
