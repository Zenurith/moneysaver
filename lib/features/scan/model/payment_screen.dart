part of 'scan.dart';

/// Labels on the payment screens of Touch 'n Go.
final _screenLabel = RegExp(
  r'^(?:transaction type|merchant(?: reference no\.?)?|payment details|'
  r'payment method|date/time|(?:e?wallet) ref(?: no\.?)?|transaction no\.?|'
  r'receiver|transfer to|duitnow ref no\.?|pay via)(?=\s|$)',
  caseSensitive: false,
);

bool _isPaymentScreen(List<String> rows) =>
    rows.where(_screenLabel.hasMatch).length >= 3;

Scan _readPayment(List<String> rows, DateTime today) {
  final date = _findDate(rows, today);
  final found = _findAmounts(rows);
  final kind = _kindOf(rows, found);
  if (kind != ScanKind.spending) return Scan(kind: kind, touchNGo: true);

  // Without a currency or a label it may be anything, such as the network speed
  // in the status bar.
  final likely = found.where((a) => a.marked || a.total).toList();
  final considered = likely.isEmpty ? found : likely;
  final totals = considered.where((a) => a.total).toList();
  final best = totals.isEmpty ? considered : totals;
  final values = {for (final amount in best) amount.value};
  // An amount without sen may have lost its point: RM1250 for RM12.50.
  final clear =
      likely.isNotEmpty && values.length == 1 && best.every((a) => a.sen);
  return Scan(
    amount: clear ? values.single : null,
    choices: clear
        ? const []
        : List.unmodifiable({for (final a in considered) a.value}),
    date: date,
    shop: _valueOf(rows, _shopLabel) ?? '',
    foreignAmount: switch (_foreign.firstMatch(rows.join('\n'))) {
      final match? => '${match[1]!.toUpperCase()} ${match[2]}',
      null => null,
    },
    touchNGo: true,
  );
}

final _shopLabel = RegExp(
  r'^(?:merchant(?! reference)|receiver|transfer to)(?:\s+|$)',
  caseSensitive: false,
);
final _typeLabel = RegExp(r'^transaction type(?:\s+|$)', caseSensitive: false);

/// Like CNY1,099.00, or JPY3,500 without decimals.
final _foreign = RegExp(
  r'^foreign amount\s+([a-z]{3})\s*(\d[\d,]*(?:\.\d{1,3})?)\s*$',
  caseSensitive: false,
  multiLine: true,
);

/// What is beside a label, or null when nothing was read there, such as a name
/// in Chinese.
String? _valueOf(List<String> rows, RegExp label) {
  for (final row in rows) {
    final match = label.firstMatch(row);
    if (match == null) continue;
    final value = _cleanName(row.substring(match.end));
    return _letters.hasMatch(value) ? value : null;
  }
  return null;
}

/// Not "received by", which is about the shop, and not a phone top-up, which is
/// spending.
final _received = RegExp(
  r'\b(?:money received|payment received|you received|you have received|'
  r'receive[ds]? from|wang diterima|terima daripada)\b',
  caseSensitive: false,
);
final _reload = RegExp(
  r'\b(?:reload|top[ -]?up|tambah nilai)\b',
  caseSensitive: false,
);
final _phone = RegExp(
  r'\b(?:mobile|prepaid|prabayar|phone|airtime|game)\b',
  caseSensitive: false,
);

ScanKind _kindOf(List<String> rows, List<_Amount> found) {
  // The minus of an amount always means that money went out.
  if (found.any((a) => a.marked && a.minus)) return ScanKind.spending;
  final type = _valueOf(rows, _typeLabel);
  // The name of a shop may have these words too.
  final said = type == null ? rows : [type];
  if (said.any(_reload.hasMatch) && !rows.any(_phone.hasMatch)) {
    return ScanKind.reload;
  }
  return found.any((a) => a.marked && a.plus) || said.any(_received.hasMatch)
      ? ScanKind.received
      : ScanKind.spending;
}
