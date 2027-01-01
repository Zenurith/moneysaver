part of 'scan.dart';

typedef _Amount = ({
  /// The index of its row.
  int row,
  int value,
  bool marked,
  bool total,

  /// Labelled as the amount after everything else, such as rounding.
  bool last,
  bool sen,
  bool plus,
  bool minus,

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
      if (value <= 0 || value > maxAmount) continue;
      final sign = '${match[1] ?? ''}${match[3] ?? ''}';
      found.add((
        row: i,
        value: value,
        marked: marked,
        total:
            _totalLabel.hasMatch(label) ||
            other != null && _lastLabel.hasMatch(label),
        last: _lastLabel.hasMatch(label),
        sen: match[5] != null,
        plus: sign.contains('+'),
        minus: sign.contains('-'),
        afterNumber: RegExp(r'\d[.,]?\s*$')
            .hasMatch(row.substring(0, match.start)),
      ));
    }
  }
  return found;
}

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
        _day(m[3]!, monthNumbers[m[2]!.toLowerCase()]!, m[1]!, today),
      for (final m in _nameDay.allMatches(row))
        _day(m[3]!, monthNumbers[m[1]!.toLowerCase()]!, m[2]!, today),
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
