import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_guard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Future<AppFailure> failure(
    Object error, {
    Map<String, String> messages = const {},
  }) async {
    try {
      await guardSupabase<void>(() async => throw error, messages: messages);
    } on AppFailure catch (failure) {
      return failure;
    }
    fail('It should fail');
  }

  test('only a server that was not reached counts as offline', () async {
    for (final error in [
      Exception('socket'),
      TimeoutException('slow'),
      AuthRetryableFetchException(),
    ]) {
      expect(await failure(error), isA<OfflineFailure>(), reason: '$error');
    }
    for (final error in [
      AuthRetryableFetchException(statusCode: '503'),
      const AuthException('expired'),
      const PostgrestException(message: 'no', code: '42501'),
    ]) {
      final found = await failure(error);
      expect(found, isNot(isA<OfflineFailure>()), reason: '$error');
    }
  });

  test('an ended session asks to sign in again', () async {
    final found = await failure(const AuthException('expired'));
    expect(found.message, contains('Sign in again'));
  });

  test('explains known database errors and hides the others', () async {
    const error = PostgrestException(message: 'secret detail', code: 'X1');
    final known = await failure(error, messages: {'X1': 'Known'});
    expect(known.message, 'Known');
    expect((await failure(error)).message, isNot(contains('secret')));
  });

  test('gives up on a request that never answers', () async {
    await expectLater(
      guardSupabase(
        () => Completer<void>().future,
        timeout: const Duration(milliseconds: 1),
      ),
      throwsA(isA<OfflineFailure>()),
    );
  });
}
