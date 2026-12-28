import '../../../models/finance.dart';

/// Which number comes first in a date like 03/04/2026.
enum DateOrder { dayFirst, monthFirst }

final _numbers = RegExp(
  r'^(\d{1,2})[/\-. ](\d{1,2})[/\-. ](\d{4}|\d{2})(?:[ T,].*)?$',
);
final _yearFirst = RegExp(
  r'^(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})(?:[ T].*)?$',
);
final _compact = RegExp(r'^(\d{4})(\d{2})(\d{2})$');
final _dayName = RegExp(
  r'^(\d{1,2})[ \-/]*([a-z]{3,9})\.?[ \-/,]*(\d{4}|\d{2})(?:[ T,].*)?$',
  caseSensitive: false,
);
final _nameDay = RegExp(
  r'^([a-z]{3,9})\.? +(\d{1,2}),? +(\d{4})(?:[ T,].*)?$',
  caseSensitive: false,
);
final _weekday = RegExp(
  r'^(mon|tue|wed|thu|fri|sat|sun)[a-z]*\.?,? +',
  caseSensitive: false,
);

/// The start of each month name, in English and Malay.
const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'mac': 3, 'apr': 4, 'may': 5, 'mei': 5, //
  'jun': 6, 'jul': 7, 'aug': 8, 'ogo': 8, 'sep': 9, 'oct': 10, 'okt': 10,
  'nov': 11, 'dec': 12, 'dis': 12,
};

/// Works out the order of the day and the month from all [dates] of a file.
/// Without an [order], [example] is a date that could be read both ways.
({DateOrder? order, String? example}) dateOrderOf(Iterable<String> dates) {
  String? example;
  var monthFirst = false;
  for (final date in dates) {
    final match = _numbers.firstMatch(date.trim());
    if (match == null) continue;
    final first = int.parse(match[1]!), second = int.parse(match[2]!);
    if (first > 12) return (order: DateOrder.dayFirst, example: null);
    if (second > 12) monthFirst = true;
    if (first != second) example ??= date.trim();
  }
  return monthFirst
      ? (order: DateOrder.monthFirst, example: null)
      : (order: example == null ? DateOrder.dayFirst : null, example: example);
}

/// Null when [text] is not a real day. A time after it is ignored.
DateTime? parseDay(String text, DateOrder order) {
  final value = text.trim().replaceFirst(_weekday, '');
  int? year, month, day;
  if (_yearFirst.firstMatch(value) ?? _compact.firstMatch(value)
      case final match?) {
    (year, month, day) = (
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  } else if (_numbers.firstMatch(value) case final match?) {
    final first = int.parse(match[1]!), second = int.parse(match[2]!);
    year = int.parse(match[3]!);
    (day, month) = order == DateOrder.dayFirst
        ? (first, second)
        : (second, first);
  } else if (_dayName.firstMatch(value) case final match?) {
    day = int.parse(match[1]!);
    month = _months[match[2]!.substring(0, 3).toLowerCase()];
    year = int.parse(match[3]!);
  } else if (_nameDay.firstMatch(value) case final match?) {
    month = _months[match[1]!.substring(0, 3).toLowerCase()];
    day = int.parse(match[2]!);
    year = int.parse(match[3]!);
  }
  if (year == null || month == null || day == null) return null;
  if (year < 100) year += 2000;
  final date = DateTime(year, month, day);
  // DateTime moves the 31st of a short month into the next one.
  return date.month == month && date.day == day ? date : null;
}

final _currencyBefore = RegExp(
  r'^(?:[a-z]{0,2}[$€£¥]|[a-z]{2,3})\s*',
  caseSensitive: false,
);
final _currencyAfter = RegExp(
  r'\s*(?:[a-z]{0,2}[$€£¥]|[a-z]{2,3})$',
  caseSensitive: false,
);
final _side = RegExp(r'\s*(cr|dr)\.?$', caseSensitive: false);

/// Signed minor units: `RM 1,234.50` gives 123450 and `(50.00)` gives -5000.
/// Zero for a zero amount, and null when it is not an amount.
int? parseSignedAmount(String text) {
  var value = text.replaceAll('\u00A0', ' ').replaceAll('−', '-').trim();
  var negative = false;
  if (_side.firstMatch(value) case final match?) {
    negative = match[1]!.toLowerCase() == 'dr';
    value = value.substring(0, match.start);
  }
  if (value.startsWith('(') && value.endsWith(')')) {
    negative = true;
    value = value.substring(1, value.length - 1).trim();
  }
  void takeSign() {
    if (value.startsWith('-') || value.startsWith('+')) {
      negative = negative || value.startsWith('-');
      value = value.substring(1).trim();
    }
  }

  // The sign can stand before or after the currency.
  takeSign();
  value = value.replaceFirst(_currencyBefore, '');
  takeSign();
  value = value.replaceFirst(_currencyAfter, '');
  if (value.endsWith('-')) {
    negative = true;
    value = value.substring(0, value.length - 1).trim();
  }
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(value)) {
    value = value.replaceAll(',', '');
  }
  if (value.startsWith('.')) value = '0$value';
  if (RegExp(r'^0+(\.0{1,2})?$').hasMatch(value)) return 0;
  final amount = minorUnits(value);
  return amount == null
      ? null
      : negative
      ? -amount
      : amount;
}

const _income = {
  'income', 'in', 'credit', 'cr', 'c', 'deposit', 'money in', 'received', //
  'pendapatan', '+',
};
const _expense = {
  'expense', 'expenses', 'out', 'debit', 'dr', 'd', 'withdrawal', //
  'money out', 'spending', 'spent', 'perbelanjaan', '-',
};

/// Null when [text] does not say whether it is income or spending.
EntryType? parseType(String text) {
  final value = text.trim().toLowerCase();
  return _income.contains(value)
      ? EntryType.income
      : _expense.contains(value)
      ? EntryType.expense
      : null;
}
