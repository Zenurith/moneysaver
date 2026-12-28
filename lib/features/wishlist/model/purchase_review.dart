import 'wish.dart';

/// What the answers to "Was it worth it?" say about the things bought.
class PurchaseReview {
  /// [worthIt] of the [answered] purchases were worth it. The rest are regrets
  /// or unsure.
  final int answered, worthIt;

  /// What was paid for the regrets, in minor units.
  final int regretted;

  /// The mood that led to the largest share of regrets. Null until there are
  /// enough answers to be fair.
  final MoodRegret? mood;
  const PurchaseReview._(
    this.answered,
    this.worthIt,
    this.regretted,
    this.mood,
  );

  factory PurchaseReview(Iterable<Wish> wishes) {
    final answered = [
      for (final wish in wishes)
        if (wish.worth != null) wish,
    ];
    final regrets = answered.where((wish) => wish.worth == WishWorth.no);
    MoodRegret? worst;
    for (final mood in WishMood.values) {
      final regret = MoodRegret(
        mood,
        regrets: regrets.where((wish) => wish.mood == mood).length,
        answered: answered.where((wish) => wish.mood == mood).length,
      );
      if (regret._isFair && (worst == null || regret._isWorseThan(worst))) {
        worst = regret;
      }
    }
    return PurchaseReview._(
      answered.length,
      answered.where((wish) => wish.worth == WishWorth.yes).length,
      regrets.fold(0, (sum, wish) => sum + (wish.paid ?? wish.price)),
      worst,
    );
  }
}

class MoodRegret {
  final WishMood mood;
  final int regrets, answered;
  const MoodRegret(this.mood, {required this.regrets, required this.answered});

  /// Fewer could be chance.
  bool get _isFair => answered >= 3 && regrets >= 2;

  /// Compares the shares without dividing. The same share of more counts more.
  bool _isWorseThan(MoodRegret other) {
    final a = regrets * other.answered, b = other.regrets * answered;
    return a != b ? a > b : regrets > other.regrets;
  }
}
