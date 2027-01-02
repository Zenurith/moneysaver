/// What can stand beside an amount in [currency], in capitals. Anything else
/// means another currency, which the app cannot convert. Of the currencies to
/// choose from, only the two dollars share a marker.
Set<String> ownMarkers(String currency) => {
  currency,
  ...switch (currency) {
    'MYR' => const ['RM', 'RINGGIT'],
    'USD' => const [r'US$', r'$'],
    'SGD' => const [r'S$', r'$'],
    'EUR' => const ['€'],
    'GBP' => const ['£'],
    _ => const <String>[],
  },
};

/// Whether [marker], like `rm` or `US$`, means [currency].
bool isOwnMarker(String marker, String currency) =>
    ownMarkers(currency).contains(marker.trim().toUpperCase());
