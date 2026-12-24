import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import '../features/export/model/file_sharer.dart';

class DeviceFileSharer implements FileSharer {
  const DeviceFileSharer();

  @override
  Future<void> share(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: mimeType)],
        fileNameOverrides: [name],
      ),
    );
  }
}
