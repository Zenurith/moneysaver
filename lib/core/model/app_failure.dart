/// A failure whose message is safe to show to the user.
class AppFailure implements Exception {
  final String message;
  const AppFailure(this.message);
  @override
  String toString() => message;
}

/// Why a change is refused while only a saved copy is on show. It may be days
/// old, so a change based on it could undo a newer one.
const viewOnlyMessage =
    'This is saved data. Connect to the internet to make changes.';

/// The server could not be reached, or did not answer in time. What was sent may
/// still have arrived.
class OfflineFailure extends AppFailure {
  const OfflineFailure([
    super.message =
        'Cannot reach Money Saver. Check your connection and try again.',
  ]);
}
