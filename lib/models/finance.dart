import 'package:intl/intl.dart';

enum EntryType { income, expense }

/// The start of each month name, in English and Malay.
const monthNumbers = {
  'jan': 1, 'feb': 2, 'mar': 3, 'mac': 3, 'apr': 4, 'may': 5, 'mei': 5, //
  'jun': 6, 'jul': 7, 'aug': 8, 'ogo': 8, 'sep': 9, 'oct': 10, 'okt': 10,
  'nov': 11, 'dec': 12, 'dis': 12,
};

/// Budget period, for example `2026-12`.
String periodOf(DateTime date) => DateFormat('yyyy-MM').format(date);

/// Calendar day, for example `2026-12-24`.
String dateOf(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// Formats minor units for display: `money(1550, 'MYR')` gives `RM 15.50`.
String money(int amount, String currency) => NumberFormat.currency(
  name: currency,
  symbol: currency == 'MYR' ? 'RM ' : '$currency ',
  decimalDigits: 2,
).format(amount / 100);

/// The largest amount the app accepts, 1,000,000,000.00 in minor units.
const maxAmount = 100000000000;

/// Parses user input to minor units: `15.50` gives `1550`.
///
/// Returns null unless it is a positive amount with up to 2 decimals and at
/// most [maxAmount].
int? minorUnits(String input) {
  final text = input.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null || whole > maxAmount ~/ 100) return null;
  final cents = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final total = whole * 100 + cents;
  return total > 0 && total <= maxAmount ? total : null;
}

/// Like [minorUnits], but zero is allowed too.
int? minorUnitsOrZero(String input) =>
    RegExp(r'^0+(\.0{1,2})?$').hasMatch(input.trim()) ? 0 : minorUnits(input);

/// Why [amount] cannot be saved, or null. Zero is refused unless [orZero].
/// [name] is what the message calls it.
String? amountError(
  int amount, {
  bool orZero = false,
  String name = 'an amount',
}) => amount < (orZero ? 0 : 1) || amount > maxAmount
    ? 'Enter $name up to 1,000,000,000.00'
    : null;

/// Why something cannot have happened on [date], or null.
String? futureDateError(DateTime date, {required DateTime today}) =>
    date.isAfter(today) ? 'Choose today or an earlier date' : null;

/// Plain text for editing an amount: `1550` gives `15.50`.
String amountInput(int amount) =>
    '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';

/// For example `December 2026`.
String monthLabel(DateTime date) => DateFormat('MMMM yyyy').format(date);

/// For example `Thu, 24 Dec 2026`.
String dayLabel(DateTime date) => DateFormat('EEE, d MMM yyyy').format(date);
