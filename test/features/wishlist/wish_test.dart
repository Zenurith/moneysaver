import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

void main() {
  Wish wish({WishStatus status = WishStatus.waiting, int price = 100}) => Wish(
    id: 'a',
    name: 'Chair',
    price: price,
    kind: WishKind.want,
    addedOn: DateTime(2026, 12, 28),
    waitDays: 7,
    status: status,
  );

  test('is ready on the last day of the wait, across a new year', () {
    expect(wish().readyOn, DateTime(2027, 1, 4));
    expect(wish().stage(DateTime(2027, 1, 3)), WishStage.waiting);
    expect(wish().stage(DateTime(2027, 1, 4)), WishStage.ready);
  });

  test('a decision outlasts the wait', () {
    final today = DateTime(2026, 12, 28);
    expect(wish(status: WishStatus.bought).stage(today), WishStage.bought);
    expect(wish(status: WishStatus.skipped).stage(today), WishStage.skipped);
  });

  test('asks 14 days after buying, once, and only when the day is known', () {
    Wish bought({DateTime? on, WishWorth? worth}) => Wish(
      id: 'a',
      name: 'Chair',
      price: 100,
      kind: WishKind.want,
      addedOn: DateTime(2026, 12),
      waitDays: 7,
      status: WishStatus.bought,
      boughtOn: on,
      worth: worth,
    );
    final day = DateTime(2026, 12, 20), due = DateTime(2027, 1, 3);
    expect(bought(on: day).reviewOn, due);
    expect(bought(on: day).needsReview(DateTime(2027, 1, 2)), isFalse);
    expect(bought(on: day).needsReview(due), isTrue);
    expect(bought(on: day, worth: WishWorth.no).needsReview(due), isFalse);
    expect(bought().needsReview(due), isFalse);
    expect(wish().needsReview(due), isFalse);
  });

  test('only skipped items count as unspent', () {
    expect(
      unspentTotal([
        wish(),
        wish(status: WishStatus.bought),
        wish(status: WishStatus.skipped, price: 250),
        wish(status: WishStatus.skipped, price: 50),
      ]),
      300,
    );
  });
}
