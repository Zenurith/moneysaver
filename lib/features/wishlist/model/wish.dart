import '../../../models/finance.dart';

/// The names are stored in the database.
enum WishKind {
  need('Need'),
  want('Want');

  final String label;
  const WishKind(this.label);
}

/// How the user felt when adding an item. The names are stored in the database.
enum WishMood {
  happy('Happy'),
  excited('Excited'),
  calm('Calm'),
  bored('Bored'),
  stressed('Stressed'),
  sad('Sad');

  final String label;
  const WishMood(this.label);
}

/// The answer to "Was it worth it?". The names are stored in the database.
enum WishWorth {
  yes('Yes'),
  unsure('Not sure'),
  no('No');

  final String label;
  const WishWorth(this.label);
}

/// The names are stored in the database.
enum WishStatus { waiting, bought, skipped }

/// Like [WishStatus], but tells whether the wait is over.
enum WishStage { ready, waiting, bought, skipped }

/// Something the user waits for before deciding to buy or skip it.
class Wish {
  /// How long after buying it the user is asked whether it was worth it.
  static const reviewDays = 14;

  final String id, name, reason;

  /// Minor units.
  final int price;
  final WishKind kind;
  final DateTime addedOn;
  final int waitDays;
  final WishStatus status;
  final WishMood? mood;

  /// Null unless bought. Also null when bought before the app kept the day and
  /// its transaction was deleted.
  final DateTime? boughtOn;

  /// Minor units, from its transaction. Null when that was deleted.
  final int? paid;
  final WishWorth? worth;
  const Wish({
    required this.id,
    required this.name,
    required this.price,
    required this.kind,
    required this.addedOn,
    required this.waitDays,
    this.reason = '',
    this.status = WishStatus.waiting,
    this.mood,
    this.boughtOn,
    this.paid,
    this.worth,
  });

  /// The first day the user can decide.
  DateTime get readyOn =>
      DateTime(addedOn.year, addedOn.month, addedOn.day + waitDays);

  /// The day to ask whether it was worth it. Null when it is not asked, because
  /// it was not bought, has an answer, or the day is unknown.
  DateTime? get reviewOn {
    final day = boughtOn;
    if (status != WishStatus.bought || worth != null || day == null) {
      return null;
    }
    return DateTime(day.year, day.month, day.day + reviewDays);
  }

  bool needsReview(DateTime today) => !(reviewOn?.isAfter(today) ?? true);

  WishStage stage(DateTime today) => switch (status) {
    WishStatus.bought => WishStage.bought,
    WishStatus.skipped => WishStage.skipped,
    WishStatus.waiting =>
      today.isBefore(readyOn) ? WishStage.waiting : WishStage.ready,
  };
}

class WishDraft {
  final String name, reason;
  final int price;
  final WishKind kind;
  final int waitDays;
  final WishMood? mood;
  const WishDraft({
    required this.name,
    required this.price,
    required this.kind,
    required this.waitDays,
    this.reason = '',
    this.mood,
  });
}

/// The price of everything skipped. It is money not spent, not money saved in
/// a goal.
int unspentTotal(Iterable<Wish> wishes) => wishes
    .where((wish) => wish.status == WishStatus.skipped)
    .fold(0, (sum, wish) => sum + wish.price);

abstract final class WishInputRules {
  static const waitChoices = [3, 7, 30];

  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    return length < 1 || length > 60 ? 'Enter a name up to 60 letters' : null;
  }

  static String? price(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 500'
      : null;

  static String? reason(String? value) =>
      (value ?? '').trim().runes.length > 200
      ? 'Use at most 200 characters'
      : null;

  static String? categoryId(String? value) =>
      (value ?? '').isEmpty ? 'Choose a category' : null;
}
