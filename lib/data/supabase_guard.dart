import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/model/app_failure.dart';

/// Runs a Supabase call and turns its errors into messages for the user.
/// [messages] explains database error codes specific to the call.
Future<T> guardSupabase<T>(
  Future<T> Function() action, {
  Map<String, String> messages = const {},
  Duration timeout = const Duration(seconds: 20),
}) async {
  try {
    return await action().timeout(timeout);
  } on AppFailure {
    rethrow;
  } on AuthRetryableFetchException catch (error) {
    // A status means the server answered, so the connection is fine.
    throw error.statusCode == null
        ? const OfflineFailure()
        : const AppFailure(_serverProblem);
  } on TimeoutException {
    throw const OfflineFailure(
      'This is taking too long. Check your connection and try again.',
    );
  } on AuthException {
    throw const AppFailure('Your session ended. Sign in again.');
  } on PostgrestException catch (error) {
    throw AppFailure(
      messages[error.code] ??
          (error.code == 'PGRST205' || error.code == 'PGRST202'
              ? 'The database is not set up yet.'
              : 'Something went wrong. Please try again.'),
    );
  } on Exception {
    // Connection errors differ by platform.
    throw const OfflineFailure();
  }
}

const _serverProblem =
    'Money Saver has a problem right now. Please try again in a few minutes.';

/// Waits for two requests at once. Unlike the built-in `wait`, it fails with
/// the original error, whose message is readable.
Future<(A, B)> waitBoth<A, B>(Future<A> a, Future<B> b) async {
  final results = await Future.wait<Object?>([a, b]);
  return (results[0] as A, results[1] as B);
}
