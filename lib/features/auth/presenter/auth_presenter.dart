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

  /// The account comes from this device, and could not be checked yet.
  final bool offline;
  final String? error, notice;
  const AuthState({
    this.account,
    this.starting = false,
    this.busy = false,
    this.offline = false,
    this.error,
    this.notice,
  });
}

/// Sends [AccountLeft] when the user signs out or deletes the account.
class AuthPresenter extends Presenter<AuthState> {
  final AuthRepository _repository;
  late final StreamSubscription<void> _sessionEnded;
  bool _restoring = false, _checking = false;

  /// Changes when a session starts or ends, so a late check is dropped.
  int _session = 0;

  AuthPresenter(this._repository) : super(const AuthState(starting: true)) {
    _sessionEnded = _repository.sessionEnded.listen((_) {
      // Sign-out and failed sign-in report their own result.
      if (state.account == null || state.busy) return;
      _session++;
      emit(const AuthState(notice: 'Your session ended. Sign in again.'));
    });
  }

  /// Starts with the saved session. An account that is known on this device is
  /// shown at once, so the app also opens without a connection. Call again to
  /// retry after a failure.
  Future<void> restore() async {
    if (_restoring || !state.starting || disposed) return;
    _restoring = true;
    emit(const AuthState(starting: true));
    try {
      if (await _repository.savedAccount() case final account?) {
        emit(AuthState(account: account));
        unawaited(check());
        return;
      }
      emit(AuthState(account: await _repository.restore()));
    } catch (error) {
      emit(AuthState(starting: true, error: error.toString()));
    } finally {
      _restoring = false;
    }
  }

  /// Checks an account shown from this device with the server. A session that is
  /// over is reported by the repository.
  Future<void> check() async {
    if (state.account == null || _checking || disposed) return;
    _checking = true;
    final session = _session;
    Account? account;
    try {
      account = await _repository.restore();
    } catch (_) {
      // Shown as offline, and checked again later.
    }
    _checking = false;
    if (session != _session || disposed) return;
    emit(
      AuthState(
        account: account ?? state.account,
        busy: state.busy,
        offline: account == null,
        error: state.error,
        notice: state.notice,
      ),
    );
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
    _session++;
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
    _session++;
    emit(
      AuthState(
        account: previous.account,
        starting: previous.starting,
        offline: previous.offline,
        busy: true,
      ),
    );
    try {
      await _repository.signOut();
      emit(const AuthState());
      if (previous.account case final account?) effect(AccountLeft(account.id));
    } catch (error) {
      emit(
        AuthState(
          account: previous.account,
          starting: previous.starting,
          offline: previous.offline,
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
      emit(AuthState(account: account, offline: state.offline, error: invalid));
      return;
    }
    _session++;
    emit(AuthState(account: account, offline: state.offline, busy: true));
    try {
      await _repository.deleteAccount(password);
      emit(const AuthState(notice: 'Your account was deleted.'));
      effect(AccountLeft(account.id));
    } catch (error) {
      emit(
        AuthState(
          account: account,
          offline: state.offline,
          error: error.toString(),
        ),
      );
    }
  }

  void clearMessages() {
    if (!state.busy && !state.starting) {
      emit(AuthState(account: state.account, offline: state.offline));
    }
  }

  @override
  void dispose() {
    _sessionEnded.cancel();
    super.dispose();
  }
}
