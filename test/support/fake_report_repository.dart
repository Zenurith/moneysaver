import 'dart:async';

import 'package:pratical/features/reports/model/report_repository.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

import 'fake_transaction_repository.dart';

/// Reports on whatever the fake transaction repository holds.
class FakeReportRepository implements ReportRepository {
  final FakeTransactionRepository transactions;
  FakeReportRepository(this.transactions);
  final loads = <List<DateTime>>[];
  Object? error;
  Completer<void>? gate;

  @override
  Future<List<List<CategoryTotal>>> load(List<DateTime> months) async {
    loads.add(months);
    final result = [
      for (final month in months)
        [
          for (final t in transactions.stored.values)
            if (periodOf(t.date) == periodOf(month))
              CategoryTotal(
                type: t.type,
                categoryId: t.categoryId,
                amount: t.amount,
              ),
        ],
    ];
    final failure = error;
    await gate?.future;
    if (failure != null) throw failure;
    return result;
  }
}
