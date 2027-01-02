/// What can stand beside an amount in [currency], in capitals. Anything else
/// means another currency, which the app cannot convert. Of the currencies to
/// choose from, only the two dollars share a marker.
Set<String> ownMarkers(String currency) => {
  currency,
  ...switch (currency) {
    'MYR' => const ['RM', 'RINGGIT'],
    'USD' => const [r'US$', r'$', 'DOLLAR', 'DOLLARS'],
    'SGD' => const [r'S$', r'$', 'DOLLAR', 'DOLLARS'],
    'EUR' => const ['€', 'EURO', 'EUROS'],
    'GBP' => const ['£'],
    _ => const <String>[],
  },
};

/// Whether [marker], like `rm` or `US$`, means [currency].
bool isOwnMarker(String marker, String currency) =>
    ownMarkers(currency).contains(marker.trim().toUpperCase());

/// Common currencies as a pattern. Codes and names that are also other words,
/// like TRY, SEK and won, are left out.
const currencyWords =
    'AED|AUD|BND|CAD|CHF|CNY|DKK|EUR|GBP|HKD|IDR|INR|JPY|KRW|MYR|NOK|NZD|PHP|'
    'QAR|RMB|SAR|SGD|THB|TWD|USD|VND|RM|RINGGIT|BAHT|DOLLARS?|EUROS?|RUPIAH|'
    'YEN|YUAN';

final _named = RegExp(
  '(?<!\\p{L})(?:\\p{L}{0,2}\\p{Sc}|(?:$currencyWords)(?!\\p{L}))|\\p{Sc}',
  caseSensitive: false,
  unicode: true,
);

/// Whether the heading of a column, like `Amount (USD)`, names [currency].
/// Null when it names none.
bool? headingIsIn(String heading, String currency) {
  final found = [for (final match in _named.allMatches(heading)) match[0]!];
  return found.isEmpty ? null : found.any((m) => isOwnMarker(m, currency));
}

const _fullNames = {
  'MYR': {'MALAYSIAN RINGGIT', 'RINGGIT MALAYSIA'},
  'USD': {'US DOLLAR', 'US DOLLARS', 'UNITED STATES DOLLAR'},
  'SGD': {'SINGAPORE DOLLAR', 'SINGAPORE DOLLARS'},
  'GBP': {'POUND STERLING', 'BRITISH POUND'},
};

/// Whether [text] is only a name or marker of [currency].
bool isNameOf(String text, String currency) =>
    isOwnMarker(text, currency) ||
    (_fullNames[currency]?.contains(text.trim().toUpperCase()) ?? false);
