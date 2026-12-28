/// The names come from the database.
enum RecordKind { transaction, transfer, correction }

/// Something that changed the balance of a money account.
class AccountRecord {
  final String id;
  final RecordKind kind;

  /// Positive for money in and negative for money out.
  final int amount;
  final DateTime date;

  /// Empty unless it is a transaction, and then it may still be.
  final String note;

  /// Null unless it is a transaction.
  final String? categoryId;

  /// The other side of a transfer. Null when that account has been deleted.
  final String? otherAccountId;

  /// What was in the account after it.
  final int balance;

  /// Totals of its whole month, also when some of its records are not loaded.
  final int monthIn, monthOut, monthEnd;
  const AccountRecord({
    required this.id,
    required this.kind,
    required this.amount,
    required this.date,
    this.note = '',
    this.categoryId,
    this.otherAccountId,
    required this.balance,
    required this.monthIn,
    required this.monthOut,
    required this.monthEnd,
  });

  int get monthStart => monthEnd - monthIn + monthOut;
}

typedef AccountRecordPage = ({List<AccountRecord> items, bool hasMore});
