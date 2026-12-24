import '../../../models/finance.dart';
import '../../transactions/model/transaction.dart';

class CategoryTotal {
  final EntryType type;
  final String categoryId;
  final int amount;
  const CategoryTotal({
    required this.type,
    required this.categoryId,
    required this.amount,
  });
}

class MonthSummary {
  final int income, spending;

  /// Expense totals, largest first.
  final List<CategoryTotal> spendingByCategory;

  /// The newest transactions of the month.
  final List<Transaction> recent;

  MonthSummary({
    required List<CategoryTotal> totals,
    required List<Transaction> recent,
  }) : income = _sum(totals, EntryType.income),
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
