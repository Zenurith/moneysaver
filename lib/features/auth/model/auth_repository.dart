import 'account.dart';

abstract interface class AuthRepository {
  /// The account from the saved session, or null when signed out.
  Future<Account?> restore();

  /// The account of the saved session as it was last loaded, without asking the
  /// server. Null when there is none on this device.
  Future<Account?> savedAccount();
  Future<Account> signIn(String email, String password);

  /// Returns null when the email address must be confirmed before signing in.
  Future<Account?> signUp(SignUpDraft draft);

  /// Emails a reset code. Succeeds even when no account uses [email], so the
  /// app never reveals who has one.
  Future<void> sendResetCode(String email);

  /// Checks the emailed [code], sets the new password and signs in. If only
  /// the password is refused, it can be called again with the same code.
  Future<Account> resetPassword({
    required String email,
    required String code,
    required String password,
  });

  /// Checks [password], then permanently deletes the signed-in account and all
  /// its data, and ends the session.
  Future<void> deleteAccount(String password);

  /// Always ends the session on this device, even without a connection.
  Future<void> signOut();

  /// Fires whenever the session ends, including when the server revokes it.
  Stream<void> get sessionEnded;
}
