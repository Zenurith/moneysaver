import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../features/csv_import/model/file_opener.dart';

class DeviceFileOpener implements FileOpener {
  const DeviceFileOpener();

  @override
  Future<({String name, Uint8List bytes})?> open() async {
    // Phones disagree on what type a CSV file is, so every file can be chosen
    // and the content is checked instead.
    final file = await openFile();
    if (file == null) return null;
    try {
      return (name: file.name, bytes: await file.readAsBytes());
    } finally {
      // Android reads a copy in the cache of the app. It may be a bank file, so
      // it must not stay there. Elsewhere this is the user's own file.
      if (Platform.isAndroid) {
        try {
          await File(file.path).delete();
        } on FileSystemException {
          // Android clears the cache itself in time.
        }
      }
    }
  }
}
