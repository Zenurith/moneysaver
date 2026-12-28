import 'dart:convert';
import 'dart:typed_data';

import '../../../core/model/app_failure.dart';

/// One row of a file, with the number of the line it starts on.
class CsvRow {
  final int line;
  final List<String> cells;
  const CsvRow(this.line, this.cells);

  /// Empty when the row is too short.
  String operator [](int column) => column < cells.length ? cells[column] : '';
}

const _maxBytes = 5 * 1024 * 1024;

/// The rows of a CSV file, without empty ones. Fails with a message for the
/// user when the file is something else.
List<CsvRow> readCsvFile(Uint8List bytes) {
  bool startsWith(List<int> mark) =>
      bytes.length >= mark.length &&
      [for (var i = 0; i < mark.length; i++) bytes[i] == mark[i]]
          .every((same) => same);
  if (startsWith(const [0x25, 0x50, 0x44, 0x46])) {
    throw const AppFailure(
      'This is a PDF, which cannot be read. Look for a CSV download instead.',
    );
  }
  // The current and the old Excel format.
  if (startsWith(const [0x50, 0x4B, 0x03, 0x04]) ||
      startsWith(const [0xD0, 0xCF, 0x11, 0xE0])) {
    throw const AppFailure(
      'This is not a CSV file. If it is a spreadsheet, open it in Excel or '
      'Google Sheets and save it as CSV first.',
    );
  }
  if (bytes.length > _maxBytes) {
    throw const AppFailure(
      'This file is too large. Split it into smaller files.',
    );
  }
  final rows = parseCsv(_decode(bytes));
  if (!rows.any((row) => row.cells.length > 1)) {
    throw const AppFailure('No table with columns was found in this file.');
  }
  return rows;
}

String _decode(Uint8List bytes) {
  if (bytes.length >= 2) {
    final little = bytes[0] == 0xFF && bytes[1] == 0xFE;
    if (little || bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final data = ByteData.sublistView(bytes);
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          data.getUint16(i, little ? Endian.little : Endian.big),
      ]);
    }
  }
  try {
    // Also drops the mark that says the text is UTF-8.
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Splits [text] into rows. The separator is the one that gives the most rows of
/// the same size, and then the widest ones.
List<CsvRow> parseCsv(String text) {
  // Excel can name the separator on a line of its own.
  final named = RegExp(r'^sep=(.)\r?\n').firstMatch(text);
  if (named != null) {
    return [
      for (final row in _split(text.substring(named.end), named[1]!))
        CsvRow(row.line + 1, row.cells),
    ];
  }
  var best = ',', bestCount = 0, bestSize = 0;
  for (final separator in const [',', ';', '\t', '|']) {
    final sizes = <int, int>{};
    for (final row in _split(text, separator, limit: 50)) {
      final size = row.cells.length;
      if (size > 1) sizes[size] = (sizes[size] ?? 0) + 1;
    }
    for (final MapEntry(key: size, value: count) in sizes.entries) {
      if (count > bestCount || count == bestCount && size > bestSize) {
        (best, bestCount, bestSize) = (separator, count, size);
      }
    }
  }
  return _split(text, best);
}

List<CsvRow> _split(String text, String separator, {int? limit}) {
  final rows = <CsvRow>[];
  final cell = StringBuffer();
  var cells = <String>[];
  var line = 1, start = 1;
  var quoted = false;

  void endCell() {
    cells.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (cells.any((value) => value.isNotEmpty)) rows.add(CsvRow(start, cells));
    cells = [];
  }

  for (var i = 0; i < text.length; i++) {
    final character = text[i];
    if (quoted) {
      if (character == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        if (character == '\n') line++;
        cell.write(character);
      }
    } else if (character == '"' && cell.toString().trim().isEmpty) {
      cell.clear();
      quoted = true;
    } else if (character == separator) {
      endCell();
    } else if (character == '\n' || character == '\r') {
      if (character == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      endRow();
      line++;
      start = line;
      if (rows.length == limit) return rows;
    } else {
      cell.write(character);
    }
  }
  endRow();
  return rows;
}
