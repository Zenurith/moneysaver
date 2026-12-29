import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/advice/model/wish_chat.dart';
import 'package:pratical/features/wishlist/model/month_money.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

void main() {
  final wish = Wish(
    id: 'w',
    name: 'Chair',
    price: 5000,
    kind: WishKind.want,
    addedOn: DateTime(2026, 12, 20),
    waitDays: 7,
  );
  WishChatItem on(DateTime today, [MonthMoney? month]) =>
      WishChatItem.of(wish, today: today, month: month);
  MonthMoney month(int income, [Map<String, int> saved = const {}]) =>
      MonthMoney(
        income: income,
        spending: 0,
        billsDue: 0,
        budgets: const [],
        savedForWishes: saved,
      );

  test('counts the days waited, up to the whole wait', () {
    expect(on(DateTime(2026, 12, 20)).daysWaited, 0);
    expect(on(DateTime(2026, 12, 24)).daysWaited, 4);
    expect(on(DateTime(2027, 1, 24)).daysWaited, 7);
    // The clock of the phone was set back.
    expect(on(DateTime(2026, 12, 1)).daysWaited, 0);
  });

  test('says how the price fits, without giving away savings', () {
    final today = DateTime(2026, 12, 24);
    expect(on(today).verdict, WishVerdict.unknown);
    expect(on(today).share, isNull);
    expect(on(today, month(10000)).verdict, WishVerdict.fits);
    expect(on(today, month(10000)).share, 50);
    expect(on(today, month(4000)).verdict, WishVerdict.wait);
    expect(on(today, month(4000)).share, isNull);
    // The share stays that of the whole price.
    expect(on(today, month(10000, {'w': 2500})).share, 50);
  });

  test('limits the length of a message', () {
    expect(WishChatRules.message('😀' * 300), isNull);
    expect(WishChatRules.message('a' * 301), isNotNull);
    expect(WishChatRules.starters.map(WishChatRules.message), [
      null,
      null,
      null,
    ]);
  });
}
