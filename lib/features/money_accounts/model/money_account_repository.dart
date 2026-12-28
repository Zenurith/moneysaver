import 'account_record.dart';
import 'money_account.dart';

abstract interface class MoneyAccountRepository {
  /// Every account with its balance, oldest first.
  Future<List<MoneyAccount>> loadAccounts();

  /// What changed the balance of an account, newest first.
  Future<AccountRecordPage> loadHistory(
    String accountId, {
    required int offset,
    required int limit,
  });

  /// Saves a new account under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe. The same goes for [addTransfer].
  Future<void> addAccount(String id, MoneyAccountDraft draft);
  Future<void> updateAccount(String id, MoneyAccountDraft draft);

  /// Keeps its transactions, without an account. Balances of other accounts do
  /// not change.
  Future<void> deleteAccount(String id);
  Future<void> addTransfer(String id, MoneyTransferDraft draft);
  Future<void> deleteTransfer(String id);

  /// Makes the balance of [accountId] exactly [balance], whatever is recorded by
  /// then. Repeating it with the same [id] never corrects twice.
  Future<void> correct(
    String id,
    String accountId, {
    required int balance,
    required DateTime date,
  });

  /// Undoes a correction.
  Future<void> deleteCorrection(String id);
}
