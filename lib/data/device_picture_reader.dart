import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../core/model/app_failure.dart';
import '../features/scan/model/picture_text.dart';

/// Reads pictures on the phone with ML Kit, which sends Google usage data but
/// not the picture or its text.
class DevicePictureReader implements PictureReader {
  final ImagePicker _picker;
  const DevicePictureReader(this._picker);

  @override
  Future<List<FoundText>?> read({required bool camera}) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        requestFullMetadata: false,
      );
    } catch (_) {
      throw AppFailure(
        camera
            ? 'The camera could not be opened.'
            : 'The pictures could not be opened.',
      );
    }
    if (file == null) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(file.path),
      );
      return [
        for (final block in result.blocks)
          for (final line in block.lines)
            (text: line.text, corners: line.cornerPoints),
      ];
    } catch (_) {
      throw const AppFailure('This picture could not be read.');
    } finally {
      await recognizer.close();
      await _delete(file);
    }
  }

  @override
  Future<void> deleteLeftovers() async {
    if (!Platform.isAndroid) return;
    try {
      final lost = await _picker.retrieveLostData();
      for (final file in lost.files ?? const <XFile>[]) {
        await _delete(file);
      }
    } catch (_) {
      // Android clears the cache itself in time.
    }
  }

  /// Phones give the app a copy, which must not stay there.
  static Future<void> _delete(XFile file) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await File(file.path).delete();
    } on FileSystemException {
      // The phone clears the cache itself in time.
    }
  }
}
