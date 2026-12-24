import 'dart:async';

import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/overview/model/overview_repository.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

import 'fake_transaction_repository.dart';

/// Summarises whatever the fake transaction repository holds.
class FakeOverviewRepository implements OverviewRepository {
  final FakeTransactionRepository transactions;
  FakeOverviewRepository(this.transactions);
  int loads = 0;
  Object? error;
  Completer<void>? gate;

  @override
  Future<MonthSummary> load(DateTime month) async {
    loads++;
    final items = [
      for (final t in transactions.stored.values)
        if (periodOf(t.date) == periodOf(month)) t,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final totals = <(EntryType, String), int>{};
    for (final t in items) {
      totals.update(
        (t.type, t.categoryId),
        (sum) => sum + t.amount,
        ifAbsent: () => t.amount,
      );
    }
    final failure = error;
    await gate?.future;
    if (failure != null) throw failure;
    return MonthSummary(
      totals: [
        for (final MapEntry(key: (type, id), value: amount) in totals.entries)
          CategoryTotal(type: type, categoryId: id, amount: amount),
      ],
      recent: items.take(5).toList(),
    );
  }
}
