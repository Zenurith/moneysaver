/// Hands a file to the user through the device's share menu.
abstract interface class FileSharer {
  /// Completes when the menu closes, whatever the user chose.
  Future<void> share(String name, List<int> bytes, {required String mimeType});
}
