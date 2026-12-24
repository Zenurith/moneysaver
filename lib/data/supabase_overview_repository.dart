import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/overview/model/month_summary.dart';
import '../features/overview/model/overview_repository.dart';
import '../features/transactions/model/transaction.dart';
import '../features/transactions/model/transaction_repository.dart';
import 'supabase_guard.dart';
import 'supabase_monthly_totals.dart';

class SupabaseOverviewRepository implements OverviewRepository {
  static const recentCount = 5;
  final SupabaseClient _client;
  final TransactionRepository _transactions;
  const SupabaseOverviewRepository(this._client, this._transactions);

  @override
  Future<MonthSummary> load(DateTime month) async {
    final (totals, recent) = await waitBoth(
      loadMonthlyTotals(_client, month),
      _transactions.load(
        TransactionFilter(month: month),
        offset: 0,
        limit: recentCount,
      ),
    );
    return MonthSummary(totals: totals, recent: recent.items);
  }
}
