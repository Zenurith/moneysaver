import 'account.dart';

abstract interface class AuthRepository {
  /// The account from the saved session, or null when signed out.
  Future<Account?> restore();
  Future<Account> signIn(String email, String password);

  /// Returns null when the email address must be confirmed before signing in.
  Future<Account?> signUp(SignUpDraft draft);

  /// Always ends the session on this device, even without a connection.
  Future<void> signOut();

  /// Fires whenever the session ends, including when the server revokes it.
  Stream<void> get sessionEnded;
}
