import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/reports/model/report_repository.dart';
import '../models/category_total.dart';
import 'supabase_monthly_totals.dart';

class SupabaseReportRepository implements ReportRepository {
  final SupabaseClient _client;
  const SupabaseReportRepository(this._client);

  @override
  Future<List<List<CategoryTotal>>> load(List<DateTime> months) => Future.wait([
    for (final month in months) loadMonthlyTotals(_client, month),
  ]);
}
