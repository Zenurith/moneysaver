import 'dart:ui' show Rect;

part 'receipt_reader.dart';

/// One line of text in a picture, and where it is.
class ReadLine {
  final String text;
  final Rect box;
  const ReadLine(this.text, this.box);
}

enum PaymentKind { spending, received, reload }

/// What a payment screenshot says. Null means it does not say, or not clearly.
class PaymentRead {
  final PaymentKind kind;

  /// Minor units.
  final int? amount;

  /// The amounts to choose from when [amount] is unclear.
  final List<int> choices;
  final DateTime? date;

  /// What was bought. Only receipts have it.
  final List<ReceiptItem> items;

  /// Whether the prices of [items] add up to the subtotal or the total. If not,
  /// something is missing or wrong.
  final bool itemsAddUp;
  const PaymentRead({
    this.kind = PaymentKind.spending,
    this.amount,
    this.choices = const [],
    this.date,
    this.items = const [],
    this.itemsAddUp = false,
  });
}

/// Reads a payment with simple rules. It would rather leave something out than
/// guess it.
PaymentRead readPayment(List<ReadLine> lines, {required DateTime today}) {
  final rows = rowsOf(lines);
  final date = _findDate(rows, today);
  final found = _findAmounts(rows);
  final kind = _kindOf(rows, plus: found.any((amount) => amount.plus));
  if (kind != PaymentKind.spending) return PaymentRead(kind: kind, date: date);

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
  return PaymentRead(
    amount: clear ? values.single : null,
    choices: clear
        ? const []
        : List.unmodifiable({for (final a in considered) a.value}),
    date: date,
  );
}

/// Lines beside each other become one row, so a label is with its value.
List<String> rowsOf(List<ReadLine> lines) => [
  for (final row in _rowsOf(lines))
    row.map((line) => line.text.trim()).join('  '),
];

List<List<ReadLine>> _rowsOf(List<ReadLine> lines) {
  final sorted = [...lines]
    ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
  final rows = <List<ReadLine>>[];
  for (final line in sorted) {
    final first = rows.lastOrNull?.first;
    final height = first == null
        ? 0
        : first.box.height < line.box.height
        ? first.box.height
        : line.box.height;
    if (first != null &&
        (line.box.center.dy - first.box.center.dy).abs() < height / 2) {
      rows.last.add(line);
    } else {
      rows.add([line]);
    }
  }
  for (final row in rows) {
    row.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return rows;
}

typedef _Amount = ({
  int value,
  bool marked,
  bool total,

  /// Labelled as the amount after everything else, such as rounding.
  bool last,
  bool sen,
  bool plus,

  /// Another number is right before it, so it may be only a part: 1 2.50.
  bool afterNumber,
});

final _amount = RegExp(
  r'(?<![\w.,/:])([+-]\s*)?((?:RM|MYR)\s*)?([+-]\s*)?'
  r'(\d{1,3}(?:,\d{3})+|\d+)(\.\d{2})?(?!\d|[.,:/-]\d|[a-z%])'
  r'(?!\s*(?:am|pm|[kmg]?b/s|%)(?!\w))',
  caseSensitive: false,
);

/// Labels of the amount that was really paid.
final _totalLabel = RegExp(
  r'\b(?:total|amount paid|paid amount|you paid|jumlah)\b',
  caseSensitive: false,
);

/// Labels of amounts that are not what was paid.
final _otherLabel = RegExp(
  r'\b(?:balance|baki|discount|diskaun|voucher|cashback|saved|savings?|'
  r'points?|limit|fee|tax|sst|subtotal|sub-total|sub total|reward|rebate)\b',
  caseSensitive: false,
);

/// Points earned, which Touch 'n Go shows beside the amount. A zero may be read
/// as the letter O.
final _pointsEarned = RegExp(
  r'(?<![\w.])[+-]?\s*(?:\d[\d,]*|O)\s*(?:points?|pts)\b',
  caseSensitive: false,
);

List<_Amount> _findAmounts(List<String> rows, {RegExp? other}) {
  final otherLabel = other ?? _otherLabel;
  final found = <_Amount>[];
  for (final (i, fullRow) in rows.indexed) {
    final row = fullRow.replaceAll(_pointsEarned, ' ');
    // A label can also be above its value, when it has no amount of its own.
    final above = i > 0 && !_amount.hasMatch(rows[i - 1]) ? rows[i - 1] : '';
    final ownLabel = row.replaceAll(_amount, ' ');
    final label = RegExp('[a-z]{3}', caseSensitive: false).hasMatch(ownLabel)
        ? ownLabel
        : above;
    if (otherLabel.hasMatch(label)) continue;
    for (final match in _amount.allMatches(row)) {
      final marked = match[2] != null;
      if (!marked && match[5] == null) continue;
      final value =
          int.tryParse(
            '${match[4]!.replaceAll(',', '')}'
            '${match[5]?.substring(1) ?? '00'}',
          ) ??
          0;
      if (value <= 0 || value > 100000000000) continue;
      final sign = '${match[1] ?? ''}${match[3] ?? ''}';
      found.add((
        value: value,
        marked: marked,
        total:
            _totalLabel.hasMatch(label) ||
            other != null && _lastLabel.hasMatch(label),
        last: _lastLabel.hasMatch(label),
        sen: match[5] != null,
        plus: sign.contains('+'),
        afterNumber: RegExp(r'\d[.,]?\s*$')
            .hasMatch(row.substring(0, match.start)),
      ));
    }
  }
  return found;
}

/// Not "received by", which is about the shop, and not a phone top-up, which is
/// spending.
final _received = RegExp(
  r'\b(?:money received|payment received|you received|you have received|'
  r'received from|wang diterima|terima daripada)\b',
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

PaymentKind _kindOf(List<String> rows, {required bool plus}) {
  if (rows.any(_reload.hasMatch) && !rows.any(_phone.hasMatch)) {
    return PaymentKind.reload;
  }
  return plus || rows.any(_received.hasMatch)
      ? PaymentKind.received
      : PaymentKind.spending;
}

const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'mac': 3, 'apr': 4, 'may': 5, 'mei': 5, //
  'jun': 6, 'jul': 7, 'aug': 8, 'ogo': 8, 'sep': 9, 'oct': 10, 'okt': 10,
  'nov': 11, 'dec': 12, 'dis': 12,
};
const _month =
    '(jan|feb|mar|mac|apr|may|mei|jun|jul|aug|ogo|sep|oct|okt|nov|dec|dis)'
    r'[a-z]*\.?';

// A time may be stuck to the year: 24/12/202614:30.
const _yearEnd = r'(?!\d(?!\d?:\d\d))';
final _yearFirst = RegExp(r'(?<!\d)(20\d\d)[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)');
final _dayFirst = RegExp(
  r'(?<![\d/.-])(\d{1,2})\s?([-/.])\s?(\d{1,2})\s?\2\s?(20\d\d)'
  '$_yearEnd',
);
final _shortYear = RegExp(
  r'(?<![\d/.-])(\d{1,2})([-/.])(\d{1,2})\2(\d\d)(?![\d/.-])',
);
final _dayName = RegExp(
  r'(?<!\d)(\d{1,2})(?:st|nd|rd|th)?[\s-]*'
  '$_month'
  r',?[\s-]*(20\d\d)'
  '$_yearEnd',
  caseSensitive: false,
);
final _nameDay = RegExp(
  r'(?<![a-z])'
  '$_month'
  r'\s*(\d{1,2})(?:st|nd|rd|th)?,?\s*(20\d\d)'
  '$_yearEnd',
  caseSensitive: false,
);
final _dateLabel = RegExp(r'\b(?:date|tarikh|paid on)\b', caseSensitive: false);

/// The only day in the picture, or the only one with a label.
DateTime? _findDate(
  List<String> rows,
  DateTime today, {
  bool shortYears = false,
}) {
  // 26/12/24 may start with the year, so a short year must be a recent day.
  DateTime? recent(DateTime? day) =>
      day == null || today.difference(day).inDays > 366 ? null : day;
  final all = <DateTime>{}, labelled = <DateTime>{};
  for (final (i, row) in rows.indexed) {
    final days = [
      for (final m in _yearFirst.allMatches(row))
        _day(m[1]!, int.parse(m[2]!), m[3]!, today),
      for (final m in _dayFirst.allMatches(row))
        _day(m[4]!, int.parse(m[3]!), m[1]!, today),
      for (final m in _dayName.allMatches(row))
        _day(m[3]!, _months[m[2]!.toLowerCase()]!, m[1]!, today),
      for (final m in _nameDay.allMatches(row))
        _day(m[3]!, _months[m[1]!.toLowerCase()]!, m[2]!, today),
      if (shortYears)
        for (final m in _shortYear.allMatches(row))
          recent(_day('20${m[4]}', int.parse(m[3]!), m[1]!, today)),
    ].nonNulls;
    all.addAll(days);
    if (_dateLabel.hasMatch(row) || i > 0 && _dateLabel.hasMatch(rows[i - 1])) {
      labelled.addAll(days);
    }
  }
  if (all.length == 1) return all.single;
  return labelled.length == 1 ? labelled.single : null;
}

/// Null when there is no such day, or it is still to come.
DateTime? _day(String year, int month, String day, DateTime today) {
  final date = DateTime(int.parse(year), month, int.parse(day));
  return date.month == month &&
          date.day == int.parse(day) &&
          !date.isAfter(today)
      ? date
      : null;
}
