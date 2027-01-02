import 'dart:convert';

import 'package:pratical/features/export/model/file_sharer.dart';

class FakeFileSharer implements FileSharer {
  final files = <String, String>{};
  List<int> lastBytes = const [];
  Object? error;
  int deletions = 0;

  @override
  Future<void> deleteFiles() async {
    deletions++;
    files.clear();
  }

  @override
  Future<void> share(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    if (error != null) throw error!;
    lastBytes = bytes;
    files[name] = utf8.decode(bytes);
  }
}
