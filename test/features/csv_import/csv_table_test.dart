import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/csv_import/model/csv_table.dart';

void main() {
  List<List<String>> cells(String text) => [
    for (final row in parseCsv(text)) row.cells,
  ];

  test('reads quotes, line breaks in cells and short rows', () {
    final rows = parseCsv(
      'a,b,c\r\n"1,5","say ""hi""","two\nlines"\r\n\r\n,,\nx\n',
    );
    expect(rows.map((row) => row.cells), [
      ['a', 'b', 'c'],
      ['1,5', 'say "hi"', 'two\nlines'],
      ['x'],
    ]);
    expect(rows.map((row) => row.line), [1, 2, 6]);
    expect(rows.last[2], '', reason: 'a short row has empty cells');
  });

  test('finds the separator', () {
    expect(cells('a;b\n1,5;2,5'), [
      ['a', 'b'],
      ['1,5', '2,5'],
    ]);
    expect(cells('a\tb\n1\t2').last, ['1', '2']);
    final named = parseCsv('sep=;\r\na;b,c');
    expect((named.single.line, named.single.cells.length), (2, 2));
  });

  test('understands the text encodings of Excel and older banks', () {
    List<String> read(List<int> bytes) =>
        readCsvFile(Uint8List.fromList(bytes)).single.cells;
    expect(read(utf8.encode('\uFEFFé,☕')), ['é', '☕']);
    expect(read(latin1.encode('é,b')), ['é', 'b']);
    expect(read([0xFF, 0xFE, 0x61, 0, 0x2C, 0, 0x62, 0]), ['a', 'b']);
    expect(read([0xFE, 0xFF, 0, 0x61, 0, 0x2C, 0, 0x62]), ['a', 'b']);
  });

  test('explains files that are not CSV', () {
    void refuses(List<int> bytes, String part) => expect(
      () => readCsvFile(Uint8List.fromList(bytes)),
      throwsA(
        isA<AppFailure>().having((e) => e.message, 'message', contains(part)),
      ),
    );
    refuses(utf8.encode('%PDF-1.7 a,b'), 'PDF');
    refuses([0x50, 0x4B, 0x03, 0x04, 1], 'save it as CSV');
    refuses(utf8.encode('hello'), 'No table');
    refuses(const [], 'No table');
    refuses(Uint8List(5 * 1024 * 1024 + 1), 'too large');
  });
}
