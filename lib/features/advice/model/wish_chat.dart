import '../../wishlist/model/month_money.dart';
import '../../wishlist/model/wish.dart';

/// What the AI is told about a wishlist item. Leaves out the price, the reason,
/// the mood and its savings goal.
class WishChatItem {
  final String name;
  final WishKind kind;
  final int daysWaited, waitDays;
  final WishVerdict verdict;

  /// The price as a percentage of what is left this month. Null when it is more
  /// than that, or not known.
  final int? share;
  const WishChatItem({
    required this.name,
    required this.kind,
    required this.daysWaited,
    required this.waitDays,
    this.verdict = WishVerdict.unknown,
    this.share,
  });

  /// Without a [month], it is not known whether the price fits.
  factory WishChatItem.of(
    Wish wish, {
    required DateTime today,
    MonthMoney? month,
  }) {
    // In UTC, so a change of the clocks never makes a day shorter.
    final days = DateTime.utc(today.year, today.month, today.day)
        .difference(
          DateTime.utc(wish.addedOn.year, wish.addedOn.month, wish.addedOn.day),
        )
        .inDays;
    return WishChatItem(
      name: wish.name,
      kind: wish.kind,
      daysWaited: days.clamp(0, wish.waitDays),
      waitDays: wish.waitDays,
      verdict: month?.verdict(wish.price, wish.id) ?? WishVerdict.unknown,
      share: month?.share(wish.price),
    );
  }
}

abstract interface class WishChatRepository {
  /// Sends [item] and the whole chat, and returns the answer. In [messages] the
  /// user and the AI take turns, with the user first and last.
  Future<String> send(WishChatItem item, List<String> messages);
}

/// The `wishlist-chat` Edge Function has the same limits.
abstract final class WishChatRules {
  /// How many messages the user can send in one chat.
  static const maxMessages = 10;
  static const maxLength = 300;

  /// To tap instead of typing the first message.
  static const starters = [
    'Do I really need this?',
    'What could I use instead?',
    'Should I wait longer?',
  ];

  static String? message(String text) => text.trim().runes.length > maxLength
      ? 'Use at most $maxLength characters'
      : null;
}
