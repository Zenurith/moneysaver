import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';

/// How a transaction is kept on this device.
Map<String, Object?> draftToJson(TransactionDraft draft) => {
  'type': draft.type.name,
  'category_id': draft.categoryId,
  'amount': draft.amount,
  'date': dateOf(draft.date),
  'note': draft.note,
  'money_account_id': draft.moneyAccountId,
};

TransactionDraft draftFromJson(Map<String, dynamic> json) => TransactionDraft(
  type: EntryType.values.byName(json['type'] as String),
  categoryId: json['category_id'] as String,
  amount: json['amount'] as int,
  date: DateTime.parse(json['date'] as String),
  note: json['note'] as String,
  moneyAccountId: json['money_account_id'] as String?,
);
