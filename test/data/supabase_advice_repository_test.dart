import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/data/supabase_advice_repository.dart';
import 'package:pratical/features/advice/model/advice_repository.dart';
import 'package:pratical/features/affordability/model/affordability.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late http.Request sent;
  late http.Response Function() answer;
  late SupabaseClient client;
  final result = Affordability(
    const AffordabilityDraft(
      income: 600000,
      livingCosts: 120000,
      repayments: 180000,
      instalment: 80000,
    ),
  );
  http.Response json(Object body, int status) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  setUp(() {
    answer = () => json({'advice': 'Some advice.'}, 200);
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent = request;
        return answer();
      }),
    );
  });
  tearDown(() => client.dispose());

  Future<String> ask() =>
      SupabaseAdviceRepository(client).ask(AdviceQuestion.lowerRisk, result);

  test('sends only percentages, the risk and the question', () async {
    expect(await ask(), 'Some advice.');
    expect(sent.url.path, '/functions/v1/financial-helper');
    expect(jsonDecode(sent.body), {
      'question': 'lower_risk',
      'risk': 'moderate',
      'now': {'repayments': 300, 'left': 500, 'debt': null},
      'after': {'repayments': 433, 'left': 366, 'debt': null},
    });
  });

  test('explains each problem', () async {
    Future<void> expectMessage(int status, String message) async {
      answer = () => json({'error': 'x'}, status);
      await expectLater(
        ask(),
        throwsA(
          predicate((Object error) => error.toString().contains(message)),
        ),
      );
    }

    await expectMessage(401, 'Sign in again');
    await expectMessage(404, 'not set up');
    await expectMessage(429, 'tomorrow');
    await expectMessage(503, 'not available right now');
    await expectMessage(200, 'not available right now');
    answer = () => throw http.ClientException('down');
    await expectLater(
      ask(),
      throwsA(
        predicate((Object error) => '$error'.contains('Check your connection')),
      ),
    );
  });
}
