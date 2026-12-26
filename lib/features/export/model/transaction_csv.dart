import '../../../models/finance.dart';
import '../../transactions/model/transaction.dart';

/// A table for Excel or Google Sheets, one row per transaction.
String transactionCsv(
  Iterable<Transaction> transactions, {
  required Map<String, String> categoryNames,
  required Map<String, String> accountNames,
  required String currency,
}) {
  final rows = [
    ['Date', 'Type', 'Category', 'Account', 'Amount ($currency)', 'Note'],
    for (final t in transactions)
      [
        dateOf(t.date),
        t.type == EntryType.income ? 'Income' : 'Expense',
        _text(categoryNames[t.categoryId] ?? ''),
        _text(accountNames[t.moneyAccountId] ?? ''),
        amountInput(t.amount),
        _text(t.note),
      ],
  ];
  return [for (final row in rows) '${row.map(_cell).join(',')}\r\n'].join();
}

/// Spreadsheets run text that starts like a formula. A leading apostrophe
/// makes them show it instead.
String _text(String value) =>
    RegExp(r'^\s*[=+\-@]').hasMatch(value) ? "'$value" : value;

String _cell(String value) => RegExp('[",\r\n]').hasMatch(value)
    ? '"${value.replaceAll('"', '""')}"'
    : value;
