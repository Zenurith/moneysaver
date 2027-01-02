import 'dart:async';

import 'package:pratical/features/auth/model/account.dart';
import 'package:pratical/features/auth/model/auth_repository.dart';

const testAccount = Account(
  id: 'user-1',
  name: 'Aina',
  email: 'aina@example.com',
  currency: 'MYR',
);

class FakeAuthRepository implements AuthRepository {
  final ended = StreamController<void>.broadcast(sync: true);
  final calls = <String>[];
  Account? saved;

  /// Who signs in next.
  Account next = testAccount;

  /// What this device remembers of the account.
  Account? onDevice;
  bool confirmEmail = false;
  Object? error;
  Completer<void>? gate;
  SignUpDraft? draft;

  Future<T> _run<T>(String call, T result) async {
    calls.add(call);
    await gate?.future;
    if (error != null) throw error!;
    return result;
  }

  @override
  Future<Account?> restore() => _run('restore', saved);
  @override
  Future<Account?> savedAccount() async => onDevice;
  @override
  Future<Account> signIn(String email, String password) =>
      _run('signIn $email', next);
  @override
  Future<Account?> signUp(SignUpDraft draft) {
    this.draft = draft;
    return _run('signUp', confirmEmail ? null : testAccount);
  }

  @override
  Future<void> sendResetCode(String email) =>
      _run('sendResetCode $email', null);
  @override
  Future<Account> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _run('resetPassword $email $code $password', testAccount);

  @override
  Future<void> deleteAccount(String password) async {
    await _run('deleteAccount $password', null);
    ended.add(null);
  }

  @override
  Future<void> signOut() async {
    await _run('signOut', null);
    ended.add(null);
  }

  @override
  Stream<void> get sessionEnded => ended.stream;
}
