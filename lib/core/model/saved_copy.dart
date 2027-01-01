/// What was loaded last, kept on this device for one signed-in user. It is only
/// a copy, so problems with it are never shown: reading gives null instead.
abstract interface class SavedCopy<T> {
  /// Null when nothing was kept for [owner].
  Future<T?> read(String owner);
  Future<void> write(String owner, T value);
  Future<void> clear();
}

/// A value with the time it was loaded, for copies that are shown with it.
class Loaded<T> {
  final T value;
  final DateTime at;
  const Loaded(this.value, this.at);
}
