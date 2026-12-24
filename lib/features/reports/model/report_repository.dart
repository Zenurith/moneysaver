import '../../../models/category_total.dart';

abstract interface class ReportRepository {
  /// Totals per category for each of [months], in the same order.
  Future<List<List<CategoryTotal>>> load(List<DateTime> months);
}
