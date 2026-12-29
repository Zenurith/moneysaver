import '../model/advice_repository.dart';

/// Whether the signed-in user agreed to send something to Google.
class Agreement {
  final AdviceConsentRepository _repository;
  String? _owner;
  bool _agreed = false;
  Agreement(this._repository);

  /// Agreed to since the app opened, or found by [check].
  bool get known => _agreed;

  void setAccount(String? owner) {
    _owner = owner;
    _agreed = false;
  }

  /// Whether the user has agreed, now or earlier on this device.
  Future<bool> check() async {
    final owner = _owner;
    if (_agreed || owner == null) return _agreed;
    var agreed = false;
    try {
      agreed = await _repository.hasAgreed(owner);
    } catch (_) {
      // Asking again is the safe choice.
    }
    if (owner != _owner) return false;
    return _agreed = _agreed || agreed;
  }

  Future<void> agree() async {
    final owner = _owner;
    if (owner == null) return;
    _agreed = true;
    try {
      await _repository.agree(owner);
    } catch (_) {
      // Counts until the app closes, then they are asked again.
    }
  }
}
