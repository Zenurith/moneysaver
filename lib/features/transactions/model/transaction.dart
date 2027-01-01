import '../../../models/finance.dart';

class Transaction {
  final String id, categoryId, note;
  final EntryType type;

  /// Positive minor units; [type] says whether it is income or an expense.
  final int amount;
  final DateTime date;

  /// Null when it does not belong to a money account.
  final String? moneyAccountId;
  const Transaction({
    required this.id,
    required this.type,
    required this.categoryId,
    required this.amount,
    required this.date,
    this.note = '',
    this.moneyAccountId,
  });
}

/// The newest transactions of a month, as kept on this device.
typedef SavedTransactions = ({
  DateTime month,
  List<Transaction> items,
  bool hasMore,
});

class TransactionDraft {
  final String categoryId, note;
  final EntryType type;
  final int amount;
  final DateTime date;
  final String? moneyAccountId;
  const TransactionDraft({
    required this.type,
    required this.categoryId,
    required this.amount,
    required this.date,
    this.note = '',
    this.moneyAccountId,
  });

  Transaction withId(String id) => Transaction(
    id: id,
    type: type,
    categoryId: categoryId,
    amount: amount,
    date: date,
    note: note,
    moneyAccountId: moneyAccountId,
  );
}

class TransactionFilter {
  /// First day of the month to show, or null for all time.
  final DateTime? month;
  final EntryType? type;
  final String? categoryId, moneyAccountId;

  /// Text to find in notes.
  final String query;
  const TransactionFilter({
    this.month,
    this.type,
    this.categoryId,
    this.moneyAccountId,
    this.query = '',
  });

  /// Whether anything other than the month narrows the list.
  bool get narrowed =>
      type != null ||
      categoryId != null ||
      moneyAccountId != null ||
      query.isNotEmpty;

  TransactionFilter copyWith({
    DateTime? Function()? month,
    EntryType? Function()? type,
    String? Function()? categoryId,
    String? Function()? moneyAccountId,
    String? query,
  }) => TransactionFilter(
    month: month == null ? this.month : month(),
    type: type == null ? this.type : type(),
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    moneyAccountId: moneyAccountId == null
        ? this.moneyAccountId
        : moneyAccountId(),
    query: query ?? this.query,
  );
}

abstract final class TransactionInputRules {
  static String? amount(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 15.50'
      : null;

  static String? categoryId(String? value) =>
      (value ?? '').isEmpty ? 'Choose a category' : null;

  static String? note(String? value) => (value ?? '').trim().runes.length > 500
      ? 'Use at most 500 characters'
      : null;
}
