import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/wishlist/model/purchase_review.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

void main() {
  Wish bought(WishWorth? worth, {WishMood? mood, int? paid}) => Wish(
    id: 'a',
    name: 'Chair',
    price: 100,
    kind: WishKind.want,
    addedOn: DateTime(2026, 12),
    waitDays: 7,
    status: WishStatus.bought,
    mood: mood,
    paid: paid,
    worth: worth,
  );

  test('counts answers, and what was paid for regrets', () {
    final review = PurchaseReview([
      bought(WishWorth.yes, paid: 1000),
      bought(WishWorth.unsure, paid: 1000),
      bought(WishWorth.no, paid: 80),
      // Its transaction is gone, so the price counts.
      bought(WishWorth.no),
      bought(null, paid: 1000),
    ]);
    expect((review.answered, review.worthIt), (4, 1));
    expect(review.regretted, 180);
    expect(review.mood, isNull, reason: 'none of them has a mood');
  });

  test('names a mood only with 3 answers and 2 regrets', () {
    List<Wish> sad(List<WishWorth?> answers) => [
      for (final worth in answers) bought(worth, mood: WishMood.sad),
    ];
    const no = WishWorth.no, yes = WishWorth.yes;
    expect(PurchaseReview(sad([no, no, null])).mood, isNull);
    expect(PurchaseReview(sad([no, yes, yes])).mood, isNull);
    final regret = PurchaseReview(sad([no, no, yes])).mood!;
    expect(
      (regret.mood, regret.regrets, regret.answered),
      (WishMood.sad, 2, 3),
    );
  });

  test('names the mood with the largest share of regrets', () {
    List<Wish> of(WishMood mood, int regrets, int answered) => [
      for (var i = 0; i < answered; i++)
        bought(i < regrets ? WishWorth.no : WishWorth.yes, mood: mood),
    ];
    WishMood? worst(List<Wish> wishes) => PurchaseReview(wishes).mood?.mood;
    expect(
      worst([...of(WishMood.happy, 3, 6), ...of(WishMood.bored, 2, 3)]),
      WishMood.bored,
    );
    expect(
      worst([...of(WishMood.happy, 2, 3), ...of(WishMood.bored, 4, 6)]),
      WishMood.bored,
      reason: 'the same share of more purchases says more',
    );
  });
}
