import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/model/app_failure.dart';
import '../core/model/saved_copy.dart';
import '../features/auth/model/account.dart';
import '../features/auth/model/auth_repository.dart';
import 'supabase_guard.dart';

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _client;
  final SavedCopy<Account> _copy;
  const SupabaseAuthRepository(this._client, this._copy);

  @override
  Stream<void> get sessionEnded => _client.auth.onAuthStateChange
      // Refresh failures while offline arrive as errors; the session remains.
      .handleError((_) {})
      .where((change) => change.event == AuthChangeEvent.signedOut);

  @override
  Future<Account?> restore() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      return await _guard(() => _account(user));
    } on AppFailure {
      // A revoked session is cleared during the request: simply signed out.
      if (_client.auth.currentUser == null) return null;
      rethrow;
    }
  }

  @override
  Future<Account?> savedAccount() async {
    final user = _client.auth.currentUser;
    return user == null ? null : _copy.read(user.id);
  }

  @override
  Future<Account> signIn(String email, String password) => _guard(() async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    return _accountOrSignOut(response.user!);
  });

  @override
  Future<Account?> signUp(SignUpDraft draft) => _guard(() async {
    final response = await _client.auth.signUp(
      email: draft.email,
      password: draft.password,
      // The database reads these when it creates the profile.
      data: {'name': draft.name, 'currency': draft.currency},
    );
    return response.session == null ? null : _accountOrSignOut(response.user!);
  });

  @override
  Future<void> sendResetCode(String email) =>
      _guard(() => _client.auth.resetPasswordForEmail(email));

  @override
  Future<Account> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _guard(() async {
    final auth = _client.auth;
    // A code works once. After it is accepted, a retry continues with the
    // session it opened.
    if (auth.currentUser?.email?.toLowerCase() != email.toLowerCase()) {
      await auth.verifyOTP(email: email, token: code, type: OtpType.recovery);
    }
    try {
      await auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (error) {
      // Already the password, for example when an earlier reply was lost.
      if (error.code != 'same_password') rethrow;
    }
    try {
      return await _account(auth.currentUser!);
    } catch (_) {
      await signOut();
      throw const AppFailure(
        'Your password was changed. Sign in with the new one.',
      );
    }
  });

  @override
  Future<void> deleteAccount(String password) => _guard(() async {
    final email = _client.auth.currentUser?.email;
    if (email == null) {
      throw const AppFailure('Your session ended. Sign in again.');
    }
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
      await _client.rpc<void>('delete_account');
    } on AuthException catch (error) {
      if (error.code != 'invalid_credentials') rethrow;
      // Also the answer when an earlier attempt worked but its reply was lost.
      if (!await _accountIsGone()) {
        throw const AppFailure('The password is incorrect.');
      }
    }
    await signOut();
  });

  Future<bool> _accountIsGone() async {
    try {
      await _client.auth.getUser();
      return false;
    } on AuthException catch (error) {
      return error.code == 'user_not_found';
    }
  }

  @override
  Future<void> signOut() async {
    unawaited(_copy.clear());
    try {
      await _client.auth.signOut();
    } on AuthException {
      // The device session is removed before the server is contacted.
    }
  }

  Future<Account> _accountOrSignOut(User user) async {
    try {
      return await _account(user);
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  Future<Account> _account(User user) async {
    final profile = await _client
        .from('profiles')
        .select('name, currency')
        .eq('id', user.id)
        .single();
    final account = Account(
      id: user.id,
      name: profile['name'] as String,
      email: user.email ?? '',
      currency: profile['currency'] as String,
    );
    // Not when the session ended while waiting for the profile.
    if (_client.auth.currentUser?.id == user.id) {
      unawaited(_copy.write(user.id, account));
    }
    return account;
  }

  Future<T> _guard<T>(Future<T> Function() action) => guardSupabase(() async {
    try {
      return await action();
    } on AuthRetryableFetchException catch (error) {
      // The email sender (SMTP) set up in Supabase refused or failed.
      if (error.message.contains('Error sending')) {
        throw const AppFailure(
          'The email could not be sent. Please try again later.',
        );
      }
      rethrow;
    } on AuthException catch (error) {
      throw AppFailure(switch (error.code) {
        'invalid_credentials' => 'The email or password is incorrect.',
        'email_not_confirmed' =>
          'Confirm your email first. Check your inbox for the link.',
        'user_already_exists' ||
        'email_exists' => 'An account with this email already exists.',
        'otp_expired' => 'This code is wrong or has expired.',
        'weak_password' => 'Choose a stronger password.',
        'over_email_send_rate_limit' || 'over_request_rate_limit' =>
          'Too many attempts. Wait a while and try again.',
        'signup_disabled' => 'New accounts are turned off right now.',
        'email_address_invalid' ||
        'email_address_not_authorized' => 'This email address cannot be used.',
        _ => 'Something went wrong. Please try again.',
      });
    }
  }, messages: const {'PGRST116': 'This account has no profile.'});
}
