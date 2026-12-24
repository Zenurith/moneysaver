import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/overview/model/month_summary.dart';
import '../features/overview/model/overview_repository.dart';
import '../features/transactions/model/transaction.dart';
import '../features/transactions/model/transaction_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseOverviewRepository implements OverviewRepository {
  static const recentCount = 5;
  final SupabaseClient _client;
  final TransactionRepository _transactions;
  const SupabaseOverviewRepository(this._client, this._transactions);

  @override
  Future<MonthSummary> load(DateTime month) async {
    final (totals, recent) = await (
      _totals(month),
      _transactions.load(
        TransactionFilter(month: month),
        offset: 0,
        limit: recentCount,
      ),
    ).waitFirstError;
    return MonthSummary(totals: totals, recent: recent.items);
  }

  Future<List<CategoryTotal>> _totals(DateTime month) => guardSupabase(
    () async {
      final rows = await _client.rpc<List<dynamic>>(
        'monthly_totals',
        params: {'month': dateOf(month)},
      );
      return [
        for (final row in rows.cast<Map<String, dynamic>>())
          CategoryTotal(
            type: EntryType.values.byName(row['type'] as String),
            categoryId: row['category_id'] as String,
            amount: row['total'] as int,
          ),
      ];
    },
    messages: const {
      'PGRST202': 'The database needs an update before totals can be shown.',
    },
  );
}

extension<A, B> on (Future<A>, Future<B>) {
  /// Like `wait`, but fails with the original error, whose message is readable.
  Future<(A, B)> get waitFirstError async {
    final results = await Future.wait<Object?>([$1, $2]);
    return (results[0] as A, results[1] as B);
  }
}
