import 'dart:typed_data';

/// Lets the user choose a file on the device.
abstract interface class FileOpener {
  /// Null when the user goes back without choosing one.
  Future<({String name, Uint8List bytes})?> open();
}
