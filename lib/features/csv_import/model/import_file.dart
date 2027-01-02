import '../../../core/model/app_failure.dart';
import '../../../models/currency.dart';
import '../../../models/finance.dart';
import 'csv_table.dart';
import 'csv_values.dart';

/// What a column of the file can hold.
enum CsvColumn {
  date,
  amount,
  moneyIn,
  moneyOut,
  type,
  currency,
  category,
  account,
  note,
}

/// One row as it was understood. With a [problem], only [line] and [text] mean
/// something.
class ImportRow {
  final int line;
  final DateTime date;
  final EntryType type;

  /// Positive minor units.
  final int amount;

  /// The names in the file, empty when it has none.
  final String category, account, note;
  final String? problem;

  /// The whole row, to recognise one with a problem.
  final String text;
  const ImportRow({
    required this.line,
    required this.date,
    required this.type,
    required this.amount,
    this.category = '',
    this.account = '',
    this.note = '',
    this.problem,
    this.text = '',
  });
}

/// A chosen file, and how its columns are read.
class ImportFile {
  static const maxRows = 5000;
  static const _maxNote = 500;
  static final _exportAmount = RegExp(r'^Amount \(([A-Z]{3})\)$');

  /// The app's own files put this before text that looks like a formula.
  static final _escaped = RegExp(r"^'(?=\s*[=+\-@])");
  final String name;
  final CsvRow header;

  /// The rows below the header.
  final List<CsvRow> body;

  /// The position of each column that is used.
  final Map<CsvColumn, int> columns;

  /// Money in and money out have a column each.
  final bool split;

  /// The user's own. An amount in another one cannot be imported.
  final String currency;

  /// The currency of a file that this app exported, and null for other files.
  final String? exportCurrency;

  /// What the user answered when the file does not tell.
  final DateOrder? chosenOrder;
  final EntryType? onlyType;

  /// Reads a positive amount as spending, like many card statements mean it.
  final bool swapped;
  final DateTime _today;
  ImportFile._({
    required this.name,
    required this.header,
    required this.body,
    required Map<CsvColumn, int> columns,
    required this.split,
    required this.currency,
    required this.exportCurrency,
    required this._today,
    this.chosenOrder,
    this.onlyType,
    this.swapped = false,
  }) : columns = Map.unmodifiable(columns);

  /// Finds the header, and guesses what each column holds. Fails when there is
  /// nothing to import.
  factory ImportFile(
    String name,
    List<CsvRow> rows, {
    required DateTime today,
    String currency = 'MYR',
  }) {
    // Bank files often start with a few lines about the account.
    var start = 0;
    var columns = const <CsvColumn, int>{};
    for (var i = 0; i < rows.length && i < 30; i++) {
      final guess = _guess(rows[i].cells, rows.skip(i + 1).take(20), currency);
      if (guess.containsKey(CsvColumn.date) && _hasAmount(guess)) {
        (start, columns) = (i, guess);
        break;
      }
    }
    if (columns.isEmpty) {
      start = rows.indexWhere((row) => row.cells.length > 1);
      if (start < 0) {
        throw const AppFailure('No table with columns was found in this file.');
      }
      columns = _guess(
        rows[start].cells,
        rows.skip(start + 1).take(20),
        currency,
      );
    }
    final body = rows.sublist(start + 1);
    if (body.isEmpty) {
      throw const AppFailure('There are no transactions in this file.');
    }
    if (body.length > maxRows) {
      throw const AppFailure(
        'This file has more than $maxRows rows. Split it into smaller files, '
        'for example one for each year.',
      );
    }
    final cells = rows[start].cells;
    final exportCurrency = cells.length == 6
        ? _exportAmount.firstMatch(cells[4])?.group(1)
        : null;
    final exported =
        exportCurrency != null &&
        [...cells.take(4), cells[5]].join(',') ==
            'Date,Type,Category,Account,Note';
    return ImportFile._(
      name: name,
      header: rows[start],
      body: List.unmodifiable(body),
      columns: exported
          ? const {
              CsvColumn.date: 0,
              CsvColumn.type: 1,
              CsvColumn.category: 2,
              CsvColumn.account: 3,
              CsvColumn.amount: 4,
              CsvColumn.note: 5,
            }
          : columns,
      split:
          !exported &&
          (columns.containsKey(CsvColumn.moneyIn) ||
              columns.containsKey(CsvColumn.moneyOut)),
      currency: currency,
      exportCurrency: exported ? exportCurrency : null,
      today: today,
    );
  }

  static bool _hasAmount(Map<CsvColumn, int> columns) =>
      columns.containsKey(CsvColumn.amount) ||
      columns.containsKey(CsvColumn.moneyIn) ||
      columns.containsKey(CsvColumn.moneyOut);

  static Map<CsvColumn, int> _guess(
    List<String> cells,
    Iterable<CsvRow> sample,
    String currency,
  ) {
    final names = [
      for (final cell in cells)
        cell.toLowerCase().replaceAll(RegExp(r'[^a-z/]+'), ' ').trim(),
    ];
    final used = <int>{};
    // The words are in order of preference, and a column is used once. One in
    // another currency is the last choice for a word.
    final order = [
      for (final foreign in const [false, true])
        for (final (i, cell) in cells.indexed)
          if ((headingIsIn(cell, currency) == false) == foreign) i,
    ];
    int? find(List<String> words, {bool Function(int column)? where}) {
      for (final word in words) {
        final pattern = RegExp('(^|[ /])$word(\$|[ /])');
        for (final i in order) {
          if (used.contains(i) || !pattern.hasMatch(names[i])) continue;
          if (where != null && !where(i)) continue;
          used.add(i);
          return i;
        }
      }
      return null;
    }

    // "Transaction type" is often the kind of payment instead.
    bool readable(int column) {
      final values = [
        for (final row in sample)
          if (row[column].isNotEmpty) row[column],
      ];
      return values.isNotEmpty &&
          values.every((value) => parseType(value) != null);
    }

    bool oneSide(int column) =>
        !(names[column].contains('debit') && names[column].contains('credit'));
    final date = find(const ['date', 'tarikh']);
    final type = find(const [
      'type', 'dr/cr', 'cr/dr', 'debit/credit', 'credit/debit', //
    ], where: readable);
    final out = find(const [
      'debit', 'withdrawals?', 'money out', 'paid out', 'out', 'keluar', //
    ], where: oneSide);
    final into = find(const [
      'credit', 'deposits?', 'money in', 'paid in', 'in', 'masuk', //
    ], where: oneSide);
    final amount = find(const ['amount', 'amaun', 'jumlah', 'value', 'total']);
    final split = out != null && into != null || amount == null;
    return {
      CsvColumn.date: ?date,
      CsvColumn.type: ?(split ? null : type),
      if (split) ...{CsvColumn.moneyOut: ?out, CsvColumn.moneyIn: ?into},
      if (!split) CsvColumn.amount: amount,
      // "Foreign currency" says something about another amount.
      CsvColumn.currency: ?find(
        const ['currency', 'ccy', 'mata wang'],
        where: (i) => const {
          'currency',
          'currency code',
          'ccy',
          'mata wang',
        }.contains(names[i]),
      ),
      CsvColumn.category: ?find(const ['category', 'kategori']),
      CsvColumn.account: ?find(const ['account', 'akaun', 'wallet']),
      CsvColumn.note: ?find(const [
        'notes?', 'description', 'transaction description', 'details?', //
        'memo', 'merchant', 'payee', 'particulars', 'remarks?', 'keterangan',
        'butiran', 'title', 'name', 'reference',
      ]),
    };
  }

  ImportFile copyWith({
    Map<CsvColumn, int>? columns,
    bool? split,
    DateOrder? chosenOrder,
    EntryType? onlyType,
    bool? swapped,
  }) => ImportFile._(
    name: name,
    header: header,
    body: body,
    columns: columns ?? this.columns,
    split: split ?? this.split,
    currency: currency,
    exportCurrency: exportCurrency,
    today: _today,
    chosenOrder: chosenOrder ?? this.chosenOrder,
    onlyType: onlyType ?? this.onlyType,
    swapped: swapped ?? this.swapped,
  );

  /// Uses the column at [position] for [column], or none.
  ImportFile withColumn(CsvColumn column, int? position) => copyWith(
    columns: {...columns}
      ..remove(column)
      ..addAll({column: ?position}),
  );

  int get width => [
    header.cells.length,
    for (final row in body.take(20)) row.cells.length,
  ].reduce((a, b) => a > b ? a : b);

  /// The name of a column, or its number when it has none.
  String columnName(int position) =>
      header[position].isEmpty ? 'Column ${position + 1}' : header[position];

  /// The first value in a column, to recognise it.
  String sampleOf(int position) => body
      .map((row) => row[position])
      .firstWhere((value) => value.isNotEmpty, orElse: () => '');

  String _cell(CsvRow row, CsvColumn column) => switch (columns[column]) {
    final position? => row[position],
    null => '',
  };

  late final _order = dateOrderOf(
    body.map((row) => _cell(row, CsvColumn.date)),
  );

  /// A date that can be read both ways, when nothing else in the file tells.
  String? get unclearDate => _order.example;

  /// Day first is the usual order here, so it is what the user starts with.
  DateOrder get order => _order.order ?? chosenOrder ?? DateOrder.dayFirst;

  bool get _signed =>
      !split &&
      columns.containsKey(CsvColumn.amount) &&
      !columns.containsKey(CsvColumn.type);
  int? _own(String text) => parseSignedAmount(text, currency: currency);
  int? _foreign(String text) => parseForeignAmount(text, currency: currency);

  /// A foreign amount is not imported, but still shows how the file is meant.
  late final _marks = [
    for (final row in body)
      if (_cell(row, CsvColumn.amount) case final text)
        if (_own(text) ?? _foreign(text) case final amount?)
          (minus: amount < 0, credit: isCredit(text)),
  ];
  late final bool _hasMinus = _marks.any((mark) => mark.minus);

  /// Only income is marked, with CR, so the rest is spending.
  late final bool _onlyCredits =
      !_hasMinus && _marks.any((mark) => mark.credit);

  /// Every amount is positive and none has a mark, so the user has to say what
  /// they are.
  bool get asksType => _signed && !_hasMinus && !_onlyCredits;

  /// Whether income and spending are told apart by the sign alone.
  bool get canSwap => _signed && _hasMinus;

  /// The columns with amounts that are used.
  List<int> get _amountColumns => [
    for (final column
        in split
            ? const [CsvColumn.moneyIn, CsvColumn.moneyOut]
            : const [CsvColumn.amount])
      ?columns[column],
  ];

  /// A column whose heading says that its amounts are in another currency.
  int? get _foreignColumn => _amountColumns
      .where((i) => headingIsIn(header[i], currency) == false)
      .firstOrNull;

  /// Whether the currency column says that this row is in another currency. The
  /// heading of the amount knows better.
  bool _isForeign(CsvRow row) {
    final said = _cell(row, CsvColumn.currency);
    return said.isNotEmpty &&
        !isNameOf(said, currency) &&
        !_amountColumns.any((i) => headingIsIn(header[i], currency) == true);
  }

  /// What is still missing before the rows can be read, or null.
  String? get missing => !columns.containsKey(CsvColumn.date)
      ? 'Choose the column with the date'
      : split &&
            !columns.containsKey(CsvColumn.moneyIn) &&
            !columns.containsKey(CsvColumn.moneyOut)
      ? 'Choose the column with money in or money out'
      : !split && !columns.containsKey(CsvColumn.amount)
      ? 'Choose the column with the amount'
      : _foreignColumn != null
      ? 'The amounts in "${columnName(_foreignColumn!)}" are not in $currency. '
            'Choose another column'
      : asksType && onlyType == null
      ? 'Choose whether this is spending or income'
      : null;

  late final List<ImportRow> rows = [for (final row in body) _read(row)];

  ImportRow _read(CsvRow row) {
    final date = parseDay(_cell(row, CsvColumn.date), order);
    final (amount, type, amountProblem) = _amountOf(row);
    final problem = date == null
        ? 'No valid date'
        : date.isBefore(DateTime(2000)) ||
              date.isAfter(DateTime(_today.year + 1, 12, 31))
        ? 'The date is too far away'
        : amountProblem;
    return ImportRow(
      line: row.line,
      date: date ?? _today,
      type: type,
      amount: amount,
      category: _text(row, CsvColumn.category),
      account: _text(row, CsvColumn.account),
      note: String.fromCharCodes(
        _text(row, CsvColumn.note).runes.take(_maxNote),
      ).trim(),
      problem: problem,
      text: row.cells.where((cell) => cell.isNotEmpty).join(' · '),
    );
  }

  String _text(CsvRow row, CsvColumn column) {
    final value = _cell(row, column);
    return (exportCurrency == null ? value : value.replaceFirst(_escaped, ''))
        .trim();
  }

  (int, EntryType, String?) _amountOf(CsvRow row) {
    const none = (0, EntryType.expense);
    (int, EntryType, String?) problem(String text) => (none.$1, none.$2, text);
    final foreign = 'Not clearly an amount in $currency';
    if (_isForeign(row)) return problem(foreign);
    if (split) {
      if ([
        CsvColumn.moneyIn,
        CsvColumn.moneyOut,
      ].any((side) => (_foreign(_cell(row, side)) ?? 0) != 0)) {
        return problem(foreign);
      }
      // The side that is not used is often empty, a dash or zero.
      int? side(CsvColumn column) {
        final text = _cell(row, column);
        return RegExp(r'^-*$').hasMatch(text)
            ? 0
            : _own(text) ?? _foreign(text);
      }

      final into = side(CsvColumn.moneyIn), out = side(CsvColumn.moneyOut);
      if (into == null || out == null) return problem('No valid amount');
      if (into != 0 && out != 0) return problem('Has both money in and out');
      if (into == 0 && out == 0) return problem('No amount');
      return into != 0
          ? (into.abs(), EntryType.income, null)
          : (out.abs(), EntryType.expense, null);
    }
    final text = _cell(row, CsvColumn.amount);
    if (_foreign(text) != null) return problem(foreign);
    final amount = _own(text);
    if (amount == null) return problem('No valid amount');
    if (amount == 0) return problem('The amount is zero');
    if (columns.containsKey(CsvColumn.type)) {
      final type = parseType(_cell(row, CsvColumn.type));
      return type == null
          ? problem('Not clear if it is income or spending')
          : (amount.abs(), type, null);
    }
    if (asksType) return (amount, onlyType ?? EntryType.expense, null);
    if (_onlyCredits) {
      return (
        amount,
        isCredit(text) ? EntryType.income : EntryType.expense,
        null,
      );
    }
    return (
      amount.abs(),
      (amount < 0) != swapped ? EntryType.expense : EntryType.income,
      null,
    );
  }
}
