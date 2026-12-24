import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/model/app_failure.dart';
import '../features/advice/model/advice_repository.dart';
import '../features/affordability/model/affordability.dart';
import 'supabase_guard.dart';

/// Asks through the `financial-helper` Edge Function, which holds the key.
class SupabaseAdviceRepository implements AdviceRepository {
  /// The largest percentage the function accepts, in tenths.
  static const _limit = 1000000;
  final SupabaseClient _client;
  const SupabaseAdviceRepository(this._client);

  static Map<String, int?> _standing(Standing standing) => {
    'repayments': standing.repaymentShare.clamp(-_limit, _limit),
    'left': standing.leftShare.clamp(-_limit, _limit),
    'debt': standing.debtShare?.clamp(-_limit, _limit),
  };

  @override
  Future<String> ask(AdviceQuestion question, Affordability result) =>
      guardSupabase(
        // Longer than the function waits for Gemini.
        timeout: const Duration(seconds: 30),
        () async {
          try {
            final response = await _client.functions.invoke(
              'financial-helper',
              body: {
                'question': question.code,
                'risk': result.risk.name,
                'now': _standing(result.now),
                'after': _standing(result.after),
              },
            );
            if (response.data case {'advice': final String advice}) {
              return advice;
            }
            throw const AppFailure(_unavailable);
          } on FunctionException catch (error) {
            // Never reached the server. The guard explains it.
            if (error.status == 0) rethrow;
            throw AppFailure(switch (error.status) {
              401 => 'Your session ended. Sign in again.',
              404 => 'Advice is not set up yet.',
              429 =>
                'You have asked all your questions for today. '
                    'Try again tomorrow.',
              _ => _unavailable,
            });
          }
        },
      );
}

const _unavailable =
    'Advice is not available right now. Your result above is not affected. '
    'Please try again later.';
