import '../../../models/category_total.dart';
import '../../../models/finance.dart';
import '../../transactions/model/transaction.dart';

/// A summary with the month it is about, as kept on this device.
typedef SavedMonth = ({DateTime month, MonthSummary summary});

class MonthSummary {
  final int income, spending;
  final List<CategoryTotal> totals;

  /// Expense totals, largest first.
  final List<CategoryTotal> spendingByCategory;

  /// The newest transactions of the month.
  final List<Transaction> recent;

  MonthSummary({
    required List<CategoryTotal> totals,
    required List<Transaction> recent,
  }) : totals = List.unmodifiable(totals),
       income = _sum(totals, EntryType.income),
       spending = _sum(totals, EntryType.expense),
       spendingByCategory = List.unmodifiable(
         totals.where((t) => t.type == EntryType.expense).toList()
           ..sort((a, b) => b.amount.compareTo(a.amount)),
       ),
       recent = List.unmodifiable(recent);

  /// Negative when more was spent than received.
  int get left => income - spending;
  bool get isEmpty => income == 0 && spending == 0 && recent.isEmpty;

  static int _sum(List<CategoryTotal> totals, EntryType type) => totals
      .where((total) => total.type == type)
      .fold(0, (sum, total) => sum + total.amount);
}
