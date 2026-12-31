import 'dart:async';
import 'dart:math';

import 'package:pratical/features/scan/model/picture_text.dart';

/// Every row is a line; ` | ` separates lines beside each other.
List<FoundText> textOfPicture(List<String> rows) => [
  for (final (y, row) in rows.indexed)
    for (final (x, text) in row.split(' | ').indexed)
      (
        text: text,
        corners: [
          Point(x * 500, y * 60),
          Point(x * 500 + 400, y * 60),
          Point(x * 500 + 400, y * 60 + 40),
          Point(x * 500, y * 60 + 40),
        ],
      ),
];

class FakePictureReader implements PictureReader {
  /// Null when the user goes back without a picture.
  List<String>? rows;
  Object? error;
  Completer<void>? gate;

  /// Whether each picture was a photo.
  final cameras = <bool>[];
  int cleanups = 0;

  @override
  Future<List<FoundText>?> read({required bool camera}) async {
    cameras.add(camera);
    final rows = this.rows;
    await gate?.future;
    if (error != null) throw error!;
    return rows == null ? null : textOfPicture(rows);
  }

  @override
  Future<void> deleteLeftovers() async => cleanups++;
}
