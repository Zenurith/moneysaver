import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/forecast/model/cash_forecast.dart';
import 'package:pratical/features/reports/model/report.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

void main() {
  /// Months up to December 2026 as (income, spending), the oldest first.
  Report report(List<(int, int)> months) => Report([
    for (final (i, (income, spending)) in months.indexed)
      (
        DateTime(2026, 13 - months.length + i),
        [
          if (income > 0)
            CategoryTotal(
              type: EntryType.income,
              categoryId: 'i',
              amount: income,
            ),
          if (spending > 0)
            CategoryTotal(
              type: EntryType.expense,
              categoryId: 'e',
              amount: spending,
            ),
        ],
      ),
  ]);
  Bill rent(DateTime due) => Bill(
    id: 'r',
    name: 'Rent',
    categoryId: 'c',
    amount: 1000,
    repeat: BillRepeat.monthly,
    dueDate: due,
  );
  CashForecast? forecast(
    List<(int, int)> months, {
    int balance = 10000,
    List<Bill> bills = const [],
    int billsPaid = 0,
    DateTime? today,
  }) => CashForecast.from(
    balance: balance,
    bills: bills,
    report: report(months),
    billsPaid: billsPaid,
    today: today ?? DateTime(2026, 12, 21, 23),
  );

  test('counts each part once', () {
    // November has 30 days: 3000 a day without the 1000 paid for rent.
    final result = forecast(
      [(50000, 91000), (20000, 7)],
      bills: [rent(DateTime(2026, 12, 28))],
      billsPaid: 1000,
    )!;
    final now = result.thisMonth, next = result.nextMonth;
    expect(now.income, 30000, reason: '20000 has already come in');
    expect(now.bills, 1000);
    expect(now.spending, 30000, reason: '10 days after today');
    expect(now.end, 9000);
    expect(next.month, DateTime(2027));
    expect(next.start, 9000);
    expect(next.income, 50000);
    expect(next.bills, 1000);
    expect(next.spending, 93000);
    expect(next.end, -35000);
    expect(result.short, same(next));
  });

  test('extra income this month is not taken away', () {
    expect(forecast([(100, 0), (500, 0)])!.thisMonth.income, 0);
  });

  test('the last day leaves no more spending this month', () {
    final result = forecast([(0, 300), (0, 0)], today: DateTime(2026, 12, 31))!;
    expect(result.thisMonth.spending, 0);
    expect(result.short, isNull);
  });

  test('averages over the months recorded, not the empty ones before', () {
    final result = forecast([(0, 0), (0, 0), (900, 300), (0, 0)])!;
    expect(result.nextMonth.income, 900);
    expect(result.nextMonth.spending, 310);
  });

  test('needs a full month', () {
    expect(forecast([(0, 0), (900, 300)]), isNull);
  });

  test('bills paid can never make spending negative', () {
    final result = forecast([(0, 300), (0, 0)], billsPaid: 500)!;
    expect(result.nextMonth.spending, 0);
  });

  test('says which month runs short first', () {
    final result = forecast([(0, 300), (0, 0)], balance: -5)!;
    expect(result.short, same(result.thisMonth));
  });
}
