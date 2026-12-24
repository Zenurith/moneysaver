import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_total.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

/// Totals per category for [month], added up by the database.
Future<List<CategoryTotal>> loadMonthlyTotals(
  SupabaseClient client,
  DateTime month,
) => guardSupabase(
  () async {
    final rows = await client.rpc<List<dynamic>>(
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
