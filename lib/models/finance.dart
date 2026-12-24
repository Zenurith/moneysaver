import 'package:intl/intl.dart';

enum EntryType { income, expense }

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

/// Parses user input to minor units: `15.50` gives `1550`.
///
/// Returns null unless it is a positive amount with up to 2 decimals and at
/// most 1,000,000,000.00.
int? minorUnits(String input) {
  final text = input.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null || whole > 1000000000) return null;
  final cents = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final total = whole * 100 + cents;
  return total > 0 && total <= 100000000000 ? total : null;
}

/// Plain text for editing an amount: `1550` gives `15.50`.
String amountInput(int amount) =>
    '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';

/// For example `December 2026`.
String monthLabel(DateTime date) => DateFormat('MMMM yyyy').format(date);

/// For example `Thu, 24 Dec 2026`.
String dayLabel(DateTime date) => DateFormat('EEE, d MMM yyyy').format(date);
