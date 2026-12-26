import 'dart:math';

import '../../bills/model/bill.dart';
import '../../reports/model/report.dart';

/// What is expected in one month, or in the rest of the current one. Amounts
/// are in minor units.
class ForecastMonth {
  final DateTime month;

  /// Expected at the start, and by the end. Negative when money runs out.
  final int start, end;
  final int income, bills, spending;
  const ForecastMonth({
    required this.month,
    required this.start,
    required this.income,
    required this.bills,
    required this.spending,
  }) : end = start + income - bills - spending;
}

/// An estimate of the money left at the end of this month and the next.
class CashForecast {
  final ForecastMonth thisMonth, nextMonth;
  const CashForecast._(this.thisMonth, this.nextMonth);

  /// The first month expected to end below zero, or null.
  ForecastMonth? get short => thisMonth.end < 0
      ? thisMonth
      : nextMonth.end < 0
      ? nextMonth
      : null;

  /// [report] ends with the current month, and its full months before that show
  /// what is usual. [billsPaid] is the part of their spending that paid bills.
  /// It is left out, because bills are counted by their due dates instead.
  /// Returns null without a full month to learn from.
  static CashForecast? from({
    required int balance,
    required Iterable<Bill> bills,
    required Report report,
    required int billsPaid,
    required DateTime today,
  }) {
    final full = report.fullMonths, usualIncome = report.averageIncome;
    if (full.isEmpty || usualIncome == null) return null;
    final spent = full.fold(0, (sum, month) => sum + month.spending);
    final usualSpending = max(0, spent - billsPaid);
    final days = full.fold(0, (sum, m) => sum + _daysIn(m.month));
    int spendingFor(int count) => (usualSpending * count / days).round();

    final month = DateTime(today.year, today.month);
    final next = DateTime(today.year, today.month + 1);
    final afterNext = DateTime(today.year, today.month + 2);
    final dueThisMonth = billsDueBefore(bills, next);
    final first = ForecastMonth(
      month: month,
      start: balance,
      // Only what has not come in yet.
      income: max(0, usualIncome - report.months.last.income),
      bills: dueThisMonth,
      spending: spendingFor(_daysIn(month) - today.day),
    );
    return CashForecast._(
      first,
      ForecastMonth(
        month: next,
        start: first.end,
        income: usualIncome,
        bills: billsDueBefore(bills, afterNext) - dueThisMonth,
        spending: spendingFor(_daysIn(next)),
      ),
    );
  }

  static int _daysIn(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;
}
