import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../features/export/model/file_sharer.dart';

class DeviceFileSharer implements FileSharer {
  final Future<Directory> Function() _cache;
  const DeviceFileSharer([this._cache = getTemporaryDirectory]);

  @override
  Future<void> share(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    await deleteFiles();
    final folder = Directory('${(await _cache()).path}/exports');
    await folder.create(recursive: true);
    final file = File('${folder.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    // The other app may still read the file after the menu closes, so it stays
    // until the next export or until the user leaves the account.
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
    );
  }

  @override
  Future<void> deleteFiles() async {
    final cache = (await _cache()).path;
    // The plugin keeps its own copy in the second one on Android.
    for (final name in const ['exports', 'share_plus']) {
      final folder = Directory('$cache/$name');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }
}
