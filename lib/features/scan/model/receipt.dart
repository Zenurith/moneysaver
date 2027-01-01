part of 'scan.dart';

class ReceiptItem {
  final String name;

  /// Null when it was not read.
  final int? quantity;

  /// For all of them together, in minor units. Below zero for a discount.
  final int price;
  const ReceiptItem(this.name, this.price, {this.quantity});

  /// For the note, like `2 x Milk 9.00`.
  String get line => [
    if ((quantity ?? 1) > 1) '$quantity x',
    name,
    '${price < 0 ? '-' : ''}${amountInput(price.abs())}',
  ].join(' ');
}

final _lastLabel = RegExp(
  r'\b(?:grand total|nett? total|total payable|total due|amount due|'
  r'total after rounding|rounded total|jumlah besar|jumlah bayaran|'
  r'jumlah perlu dibayar)\b',
  caseSensitive: false,
);
final _rounding = RegExp(
  r'\b(?:rounding|round adj|pelarasan|penggenapan)\b',
  caseSensitive: false,
);

/// "Total (incl. SST)" is still the total.
final _taxIncluded = RegExp(
  r'\(?\binc(?:l(?:usive|uding|udes|\.)?|\.)?\s*(?:of\s*)?(?:\d+\s*%\s*)?'
  r'(?:sst|gst|tax)\b\)?',
  caseSensitive: false,
);
final _receiptOtherLabel = RegExp(
  '${_otherLabel.pattern}'
  r'|\b(?:cash|tunai|change|tendered|service charge|gst|excl\w*)\b'
  r'|\btotal\s+(?:qty|quantity|items?)\b'
  r'|^\s*(?:rounding|round adj|pelarasan|penggenapan)\b',
  caseSensitive: false,
);

/// The names of the columns, like "Product  Qty  Total".
final _columnName = RegExp(
  r'\b(?:product|item|items|description|barang|perkara|qty|quantity|kuantiti|'
  r'price|harga|amount|total|jumlah|u/?price|unit price)\b',
  caseSensitive: false,
);

/// The first row after the products.
final _summary = RegExp(
  r'^\s*(?:sub-?\s?total|total|grand total|nett? total|jumlah|rounding|'
  r'round adj|pelarasan|penggenapan|sst|gst|tax|service charge|amount due|'
  r'cash|tunai|change|credit card|debit card|visa|mastercard)\b',
  caseSensitive: false,
);
final _subtotal = RegExp(r'^\s*sub-?\s?total\b', caseSensitive: false);
final _card = RegExp(
  r'\b(?:credit card|debit card|visa|master ?card|mydebit|duitnow|qr pay|'
  r"touch 'n go|tng|e-?wallet|grabpay|boost)\b",
  caseSensitive: false,
);

/// Details below a product that are not part of its name.
final _detail = RegExp(
  r'^\s*(?:variant|sku|barcode|colou?r|size|s/n|serial(?: no)?)\s*:',
  caseSensitive: false,
);
final _letters = RegExp(r'\p{L}{2}', unicode: true);

bool _isHeader(String row) =>
    !_amount.allMatches(row).any((m) => m[5] != null) &&
    _columnName.allMatches(row).length >= 2;

/// The amounts with sen in [row]. A minus makes one negative.
List<({int value, Match match})> _prices(String row) => [
  for (final match in _amount.allMatches(row))
    if (match[5] != null)
      (
        value:
            int.parse(
              '${match[4]!.replaceAll(',', '')}${match[5]!.substring(1)}',
            ) *
            ('${match[1] ?? ''}${match[3] ?? ''}'.contains('-') ? -1 : 1),
        match: match,
      ),
];

/// Reads a paper receipt. It has many amounts, so the total is clear only when
/// it has a label, or when the receipt confirms it in another way.
Scan _readReceipt(List<String> rows, DateTime today) {
  final header = rows.indexWhere(_isHeader);
  final items = _findItems(rows, header);
  // Of the products and what comes after, where that starts.
  var end = rows.indexWhere(_summary.hasMatch, header + 1);
  if (end < 0) end = rows.length;

  final found = _findAmounts([
    for (final (i, row) in rows.indexed)
      // "Total" above a column is not a label of the total.
      i == header ? '' : row.replaceAll(_taxIncluded, ' '),
  ], other: _receiptOtherLabel);
  final totals = found.where((a) => a.total).toList();
  final rounding = _findRounding(rows);
  final best = rounding == null
      ? _lastOr(totals, totals)
      : _afterRounding(totals, rounding);
  final values = {for (final amount in best) amount.value};
  final sum = items.fold(0, (sum, item) => sum + item.price);
  final int? amount;
  if (totals.isEmpty) {
    amount = _unlabelledTotal(rows.sublist(end), sum);
  } else if (values.length == 1 && best.every((a) => a.sen && !a.afterNumber)) {
    amount = values.single;
  } else {
    amount = null;
  }
  final choices = {
    for (final a in totals.isEmpty ? found : totals) ...[
      a.value,
      // What was paid may be only beside "Cash", which is left out.
      if (rounding != null && a.total && a.row < rounding.row)
        a.value + rounding.value,
    ],
  };
  final subtotals = {
    for (final row in rows.sublist(end))
      if (_subtotal.hasMatch(row))
        for (final price in _prices(row)) price.value,
  };
  return Scan(
    amount: amount,
    choices: amount != null
        ? const []
        // The total is among the largest.
        : List.unmodifiable(
            (choices.toList()..sort((a, b) => b.compareTo(a))).take(5),
          ),
    date: _findDate(rows, today, shortYears: true),
    shop: _findShop(rows.sublist(0, header < 0 ? null : header)),
    items: List.unmodifiable(items),
    itemsAddUp: items.isNotEmpty && (sum == amount || subtotals.contains(sum)),
  );
}

List<_Amount> _lastOr(List<_Amount> totals, List<_Amount> otherwise) {
  final last = totals.where((a) => a.last).toList();
  return last.isEmpty ? otherwise : last;
}

/// The first rounding that changes the total, like "Rounding -0.02". The row
/// "Total after rounding" has the total itself.
({int row, int value})? _findRounding(List<String> rows) {
  for (final (i, row) in rows.indexed) {
    if (!_rounding.hasMatch(row)) continue;
    final isTotal = _totalLabel.hasMatch(row) || _lastLabel.hasMatch(row);
    for (final (:value, match: _) in _prices(row)) {
      if (value != 0 && (!isTotal || value.abs() < 10)) {
        return (row: i, value: value);
      }
    }
  }
  return null;
}

/// The totals that surely include [rounding]. Even a "Nett total" above it may
/// not. A plain "Total" below it may be about something else, such as the tax,
/// so it must fit a total above. The minus of the rounding may not be read.
List<_Amount> _afterRounding(
  List<_Amount> totals,
  ({int row, int value}) rounding,
) {
  final below = totals.where((a) => a.row > rounding.row).toList();
  final above = totals.where((a) => a.row < rounding.row);
  return _lastOr(below, [
    for (final amount in below)
      if (above.any(
        (a) => (a.value - amount.value).abs() == rounding.value.abs(),
      ))
        amount,
  ]);
}

/// Some receipts show the total without a label. It is clear when it is there
/// twice, such as with the card, or is also what the products cost.
int? _unlabelledTotal(List<String> summary, int sum) {
  final paid = [
    for (final row in summary)
      if (_card.hasMatch(row) || !_letters.hasMatch(_withoutPrices(row)))
        for (final price in _prices(row))
          if (price.value > 0) price.value,
  ];
  return paid.toSet().length == 1 && (paid.length > 1 || paid.first == sum)
      ? paid.first
      : null;
}

String _withoutPrices(String row) => row.replaceAll(_amount, ' ');

/// The products are between the names of the columns and the subtotal.
///
/// The price is beside the name, whose next lines are then below it, or on its
/// own line below the name.
List<ReceiptItem> _findItems(List<String> rows, int header) {
  final items = <ReceiptItem>[];
  // Lines without a price, which belong to the product before or after them.
  var names = <String>[];
  // Whether the price of the last product was beside its name.
  var beside = false;
  void addToLast() {
    if (beside && items.isNotEmpty && names.isNotEmpty) {
      final last = items.removeLast();
      items.add(
        ReceiptItem(
          [last.name, ...names].join(' '),
          last.price,
          quantity: last.quantity,
        ),
      );
    }
    names = [];
  }

  for (final row in rows.skip(header + 1)) {
    if (_summary.hasMatch(row)) break;
    if (_detail.hasMatch(row)) continue;
    final prices = _prices(row);
    if (prices.isEmpty) {
      final name = _cleanName(row);
      // Without the names of the columns, only the line right above a price can
      // be a product. The others are about the shop.
      if (header < 0 && items.isEmpty) names = [];
      if (_letters.hasMatch(name)) names.add(name);
      continue;
    }
    final price = prices.last.value;
    final before = row.substring(0, prices.first.match.start);
    final (name, quantity) = _splitQuantity(before);
    if (_letters.hasMatch(name)) {
      addToLast();
      items.add(ReceiptItem(name, price, quantity: quantity));
      beside = true;
    } else if (beside &&
        prices.length == 1 &&
        price * (items.last.quantity ?? 1) == items.last.price) {
      // The price of one, repeated below the product.
      addToLast();
    } else if (names.isNotEmpty) {
      items.add(ReceiptItem(names.join(' '), price, quantity: quantity));
      names = [];
      beside = false;
    }
  }
  addToLast();
  return items;
}

/// "Milk  2 x" and "2 x Milk" are both two of "Milk". A number without an x
/// counts only when it is apart from the name, as in its own column.
(String, int?) _splitQuantity(String text) {
  final match =
      RegExp(
        r'(?:^|\s)(\d{1,3})\s*[x@]\s*$',
        caseSensitive: false,
      ).firstMatch(text) ??
      RegExp(r'(?:^\s*|\s{2,})(\d{1,3})\s*$').firstMatch(text) ??
      RegExp(r'^\s*(\d{1,3})\s*x\s', caseSensitive: false).firstMatch(text) ??
      RegExp(r'^\s*(\d{1,3})\s{2,}').firstMatch(text);
  final quantity = match == null ? 0 : int.parse(match[1]!);
  return quantity == 0
      ? (_cleanName(text), null)
      : (_cleanName(text.replaceRange(match!.start, match.end, ' ')), quantity);
}

/// Without a barcode in front and spaces that are not needed.
String _cleanName(String text) => text
    .replaceFirst(RegExp(r'^\s*\d{6,}\s+'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Words of a heading, before the name of the shop.
final _heading = RegExp(
  r'^\W*(?:(?:tax |simplified )?(?:invoice|receipt)|resit|invois|welcome.*|'
  r'selamat datang.*|\d{1,2}:\d{2}.*)\W*$',
  caseSensitive: false,
);

/// The name may be cut off, so the first line can also be the address.
final _notShop = RegExp(
  r',|@|www\.|\d{5}|:|'
  r'\b(?:jalan|jln|lot|floor|tingkat|taman|tel|fax|no\.|reg|sst|date|tarikh|'
  r'table|order|cashier)\b',
  caseSensitive: false,
);

/// The first line that is not a heading, if that looks like a name.
String _findShop(List<String> rows) {
  for (final row in rows.take(4)) {
    final name = _cleanName(row);
    if (!_letters.hasMatch(name) || _heading.hasMatch(name)) continue;
    return _notShop.hasMatch(name) ||
            _prices(row).isNotEmpty ||
            _summary.hasMatch(name) ||
            name.runes.length > 60
        ? ''
        : name;
  }
  return '';
}
