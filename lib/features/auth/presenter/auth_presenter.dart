import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../model/account.dart';
import '../model/auth_input_rules.dart';
import '../model/auth_repository.dart';

class AuthState {
  final Account? account;

  /// True until the saved session has been checked. An [error] alongside it
  /// means the check failed and can be retried.
  final bool starting;
  final bool busy;
  final String? error, notice;
  const AuthState({
    this.account,
    this.starting = false,
    this.busy = false,
    this.error,
    this.notice,
  });
}

class AuthPresenter extends Presenter<AuthState> {
  final AuthRepository _repository;
  late final StreamSubscription<void> _sessionEnded;
  bool _restoring = false;

  AuthPresenter(this._repository) : super(const AuthState(starting: true)) {
    _sessionEnded = _repository.sessionEnded.listen((_) {
      // Sign-out and failed sign-in report their own result.
      if (state.account == null || state.busy) return;
      emit(const AuthState(notice: 'Your session ended. Sign in again.'));
    });
  }

  /// Checks the saved session. Call again to retry after a failure.
  Future<void> restore() async {
    if (_restoring || !state.starting || disposed) return;
    _restoring = true;
    emit(const AuthState(starting: true));
    try {
      emit(AuthState(account: await _repository.restore()));
    } catch (error) {
      emit(AuthState(starting: true, error: error.toString()));
    } finally {
      _restoring = false;
    }
  }

  Future<bool> signIn(String email, String password) => _authenticate(
    AuthInputRules.email(email) ?? AuthInputRules.password(password),
    () => _repository.signIn(email.trim(), password),
  );

  /// Returns false when the user still has to confirm their email; the state
  /// then carries a notice.
  Future<bool> signUp(SignUpDraft draft) => _authenticate(
    AuthInputRules.name(draft.name) ??
        AuthInputRules.email(draft.email) ??
        AuthInputRules.newPassword(draft.password) ??
        AuthInputRules.currency(draft.currency),
    () => _repository.signUp(
      SignUpDraft(
        name: draft.name.trim(),
        email: draft.email.trim(),
        password: draft.password,
        currency: draft.currency,
      ),
    ),
  );

  /// Emails a password reset code. Returns whether to ask for the code next.
  Future<bool> sendResetCode(String email) async {
    if (state.busy || state.starting || state.account != null || disposed) {
      return false;
    }
    final invalid = AuthInputRules.email(email);
    if (invalid != null) {
      emit(AuthState(error: invalid));
      return false;
    }
    emit(const AuthState(busy: true));
    try {
      await _repository.sendResetCode(email.trim());
      emit(
        const AuthState(
          notice:
              'If this email has an account, a code is on its way. '
              'Check your spam folder too.',
        ),
      );
      return !disposed;
    } catch (error) {
      emit(AuthState(error: error.toString()));
      return false;
    }
  }

  /// Sets a new password with the emailed code, then signs in.
  Future<bool> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _authenticate(
    AuthInputRules.email(email) ??
        AuthInputRules.resetCode(code) ??
        AuthInputRules.newPassword(password),
    () => _repository.resetPassword(
      email: email.trim(),
      code: code.trim(),
      password: password,
    ),
  );

  /// Call when the user leaves the reset screen without finishing. A correct
  /// code opens a session, which must not outlive an abandoned reset.
  Future<void> cancelReset() async {
    if (state.busy || state.account != null || disposed) return;
    clearMessages();
    await _repository.signOut();
  }

  Future<bool> _authenticate(
    String? invalid,
    Future<Account?> Function() action,
  ) async {
    if (state.busy || state.starting || state.account != null || disposed) {
      return false;
    }
    if (invalid != null) {
      emit(AuthState(error: invalid));
      return false;
    }
    emit(const AuthState(busy: true));
    try {
      final account = await action();
      emit(
        AuthState(
          account: account,
          notice: account == null
              ? 'Check your email for a confirmation link, then sign in.'
              : null,
        ),
      );
      return account != null && !disposed;
    } catch (error) {
      emit(AuthState(error: error.toString()));
      return false;
    }
  }

  /// Also usable from the failed-restore screen, to start over.
  Future<void> signOut() async {
    if (state.busy || _restoring || disposed) return;
    final previous = state;
    emit(
      AuthState(
        account: previous.account,
        starting: previous.starting,
        busy: true,
      ),
    );
    try {
      await _repository.signOut();
      emit(const AuthState());
    } catch (error) {
      emit(
        AuthState(
          account: previous.account,
          starting: previous.starting,
          error: error.toString(),
        ),
      );
    }
  }

  /// Permanently deletes the account and all its data.
  Future<void> deleteAccount(String password) async {
    final account = state.account;
    if (account == null || state.busy || disposed) return;
    final invalid = AuthInputRules.password(password);
    if (invalid != null) {
      emit(AuthState(account: account, error: invalid));
      return;
    }
    emit(AuthState(account: account, busy: true));
    try {
      await _repository.deleteAccount(password);
      emit(const AuthState(notice: 'Your account was deleted.'));
    } catch (error) {
      emit(AuthState(account: account, error: error.toString()));
    }
  }

  void clearMessages() {
    if (!state.busy && !state.starting) {
      emit(AuthState(account: state.account));
    }
  }

  @override
  void dispose() {
    _sessionEnded.cancel();
    super.dispose();
  }
}
