import '../../../models/finance.dart';

/// The names are stored in the database.
enum MoneyAccountKind { bank, cash, ewallet }

/// Where some of the user's money is. Not the account they sign in with.
class MoneyAccount {
  final String id, name;
  final MoneyAccountKind kind;

  /// What was in it when it was added. Never negative.
  final int opening;

  /// Negative when more was spent than recorded in it.
  final int balance;
  const MoneyAccount({
    required this.id,
    required this.name,
    required this.kind,
    required this.opening,
    required this.balance,
  });
}

class MoneyAccountDraft {
  final String name;
  final MoneyAccountKind kind;
  final int opening;
  const MoneyAccountDraft({
    required this.name,
    required this.kind,
    required this.opening,
  });
}

/// Money moved between two of the user's accounts. Neither income nor spending.
class MoneyTransfer {
  final String id;

  /// Null when that account has been deleted.
  final String? fromId, toId;
  final int amount;
  final DateTime date;
  const MoneyTransfer({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.amount,
    required this.date,
  });
}

class MoneyTransferDraft {
  final String fromId, toId;
  final int amount;
  final DateTime date;
  const MoneyTransferDraft({
    required this.fromId,
    required this.toId,
    required this.amount,
    required this.date,
  });
}

/// A balance made to match the real one. Neither income nor spending.
class MoneyCorrection {
  final String id, accountId;

  /// Positive when there was more than recorded, negative when there was less.
  final int amount;
  final DateTime date;
  const MoneyCorrection({
    required this.id,
    required this.accountId,
    required this.amount,
    required this.date,
  });
}

/// The account to preselect: the one used last, or the only one there is.
String? suggestedMoneyAccount(List<MoneyAccount> accounts, String? lastUsed) =>
    accounts.any((account) => account.id == lastUsed)
    ? lastUsed
    : accounts.length == 1
    ? accounts.single.id
    : null;

abstract final class MoneyAccountInputRules {
  /// Like [minorUnits], but an empty account may also start at zero.
  static int? openingUnits(String input) =>
      RegExp(r'^0+(\.0{1,2})?$').hasMatch(input.trim()) ? 0 : minorUnits(input);

  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    return length < 1 || length > 40 ? 'Enter a name up to 40 letters' : null;
  }

  static String? opening(String? value) => openingUnits(value ?? '') == null
      ? 'Enter an amount like 250, or 0'
      : null;

  static String? amount(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 50'
      : null;

  static String? transfer(String? fromId, String? toId) =>
      fromId == null || toId == null
      ? 'Choose both accounts'
      : fromId == toId
      ? 'Choose two different accounts'
      : null;
}
