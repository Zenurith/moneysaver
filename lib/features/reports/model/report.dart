import '../../../models/category_total.dart';
import '../../../models/finance.dart';

class ReportMonth {
  final DateTime month;
  final int income, spending;
  const ReportMonth({
    required this.month,
    required this.income,
    required this.spending,
  });

  /// Negative when more was spent than received.
  int get left => income - spending;
  bool get isEmpty => income == 0 && spending == 0;
}

/// Several months up to and including the current one.
class Report {
  /// Oldest first, including months with nothing recorded.
  final List<ReportMonth> months;

  /// Expense totals over the whole period, largest first.
  final List<CategoryTotal> spendingByCategory;

  Report._(this.months, this.spendingByCategory);

  factory Report(List<(DateTime, List<CategoryTotal>)> totalsByMonth) {
    int sum(List<CategoryTotal> totals, EntryType type) => totals
        .where((total) => total.type == type)
        .fold(0, (sum, total) => sum + total.amount);
    final byCategory = <String, int>{};
    for (final (_, totals) in totalsByMonth) {
      for (final total in totals) {
        if (total.type != EntryType.expense) continue;
        byCategory[total.categoryId] =
            (byCategory[total.categoryId] ?? 0) + total.amount;
      }
    }
    return Report._(
      List.unmodifiable([
        for (final (month, totals) in totalsByMonth)
          ReportMonth(
            month: month,
            income: sum(totals, EntryType.income),
            spending: sum(totals, EntryType.expense),
          ),
      ]),
      List.unmodifiable(
        [
          for (final MapEntry(key: id, value: amount) in byCategory.entries)
            CategoryTotal(
              type: EntryType.expense,
              categoryId: id,
              amount: amount,
            ),
        ]..sort((a, b) => b.amount.compareTo(a.amount)),
      ),
    );
  }

  bool get isEmpty => months.every((month) => month.isEmpty);

  int get left => months.fold(0, (sum, month) => sum + month.left);

  /// Finished months, starting from the first with anything recorded. Leaves
  /// out the current month, which would pull an average down.
  List<ReportMonth> get fullMonths => months
      .take(months.length - 1)
      .skipWhile((month) => month.isEmpty)
      .toList();

  /// Average spending per full month, or null when there is none yet.
  int? get averageSpending => _average((month) => month.spending);

  /// Average income per full month, or null when there is none yet.
  int? get averageIncome => _average((month) => month.income);

  int? _average(int Function(ReportMonth) amount) {
    final full = fullMonths;
    if (full.isEmpty) return null;
    final total = full.fold(0, (sum, month) => sum + amount(month));
    return (total / full.length).round();
  }
}

/// The gap between chart gridlines, in minor units: the smallest of 1, 2 or 5
/// times a power of ten that fits [largest] within four gaps.
int chartStep(int largest) {
  var power = 1;
  while (true) {
    for (final factor in const [1, 2, 5]) {
      if (factor * power * 4 >= largest) return factor * power;
    }
    power *= 10;
  }
}
