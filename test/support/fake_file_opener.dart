import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:pratical/features/csv_import/model/file_opener.dart';

class FakeFileOpener implements FileOpener {
  String name = 'bank.csv';

  /// Null when the user goes back without choosing a file.
  String? text;
  Object? error;
  Completer<void>? gate;

  @override
  Future<({String name, Uint8List bytes})?> open() async {
    await gate?.future;
    if (error != null) throw error!;
    final text = this.text;
    return text == null ? null : (name: name, bytes: utf8.encode(text));
  }
}
