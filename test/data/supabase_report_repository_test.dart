import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_report_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late bool failNovember;
  late SupabaseClient client;
  setUp(() {
    failNovember = false;
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final month = (jsonDecode(request.body) as Map)['month'] as String;
        final november = month == '2026-11-01';
        // The earlier month answers last.
        if (november) await Future<void>.delayed(Duration.zero);
        if (november && failNovember) throw http.ClientException('down');
        return http.Response(
          jsonEncode([
            {
              'type': 'expense',
              'category_id': 'food',
              'total': november ? 11 : 12,
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });
  tearDown(() => client.dispose());

  final months = [DateTime(2026, 11), DateTime(2026, 12)];

  test('keeps months in order whichever answers first', () async {
    final result = await SupabaseReportRepository(client).load(months);
    expect([for (final totals in result) totals.single.amount], [11, 12]);
  });

  test('one missing month fails the report instead of hiding it', () async {
    failNovember = true;
    await expectLater(
      SupabaseReportRepository(client).load(months),
      throwsA(isA<AppFailure>()),
    );
  });
}
