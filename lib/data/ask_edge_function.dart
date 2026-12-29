import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/model/app_failure.dart';
import 'supabase_guard.dart';

/// Asks the AI through an Edge Function, which holds the key. [unavailable] is
/// the message when it cannot answer.
Future<String> askEdgeFunction(
  SupabaseClient client,
  String name,
  Map<String, Object?> body, {
  required String unavailable,
}) => guardSupabase(
  // Longer than the function waits for Gemini.
  timeout: const Duration(seconds: 30),
  () async {
    try {
      final response = await client.functions.invoke(name, body: body);
      if (response.data case {'advice': final String advice}) return advice;
      throw AppFailure(unavailable);
    } on FunctionException catch (error) {
      // Never reached the server. The guard explains it.
      if (error.status == 0) rethrow;
      throw AppFailure(switch (error.status) {
        401 => 'Your session ended. Sign in again.',
        404 => 'Advice is not set up yet.',
        429 =>
          'You have asked all your questions for today. '
              'Try again tomorrow.',
        _ => unavailable,
      });
    }
  },
);
