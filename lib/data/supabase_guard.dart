import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/model/app_failure.dart';

/// Runs a Supabase call and turns its errors into messages for the user.
/// [messages] explains database error codes specific to the call.
Future<T> guardSupabase<T>(
  Future<T> Function() action, {
  Map<String, String> messages = const {},
}) async {
  try {
    return await action().timeout(const Duration(seconds: 20));
  } on AppFailure {
    rethrow;
  } on AuthRetryableFetchException {
    throw const AppFailure(_offline);
  } on AuthException {
    throw const AppFailure('Your session ended. Sign in again.');
  } on PostgrestException catch (error) {
    throw AppFailure(
      messages[error.code] ??
          (error.code == 'PGRST205'
              ? 'The database is not set up yet.'
              : 'Something went wrong. Please try again.'),
    );
  } on Exception {
    // Connection errors differ by platform.
    throw const AppFailure(_offline);
  }
}

const _offline =
    'Cannot reach Money Saver. Check your connection and try again.';
