import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/features/wishlist/presenter/wishlist_presenter.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_savings_repository.dart';
import '../../../support/fake_transaction_repository.dart';
import '../../../support/fake_wishlist_repository.dart';

void main() {
  final today = DateTime(2026, 12, 24);
  late FakeTransactionRepository transactions;
  late FakeWishlistRepository repository;
  late WishlistPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    transactions = FakeTransactionRepository();
    repository = FakeWishlistRepository(transactions)..put('chair');
    presenter = WishlistPresenter(
      repository,
      now: () => DateTime(2026, 12, 24, 15, 30),
    );
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('a');
  });
  tearDown(() => presenter.dispose());

  Wish chair() => presenter.state.find('chair')!;
  Future<bool> buy(
    Wish wish, {
    int amount = 8000,
    String categoryId = 'food',
    DateTime? on,
  }) => presenter.buy(
    wish,
    categoryId: categoryId,
    amount: amount,
    boughtOn: on ?? today,
  );
  WishDraft draft({
    String name = 'Phone',
    int price = 3000,
    String reason = '',
    int waitDays = 7,
  }) => WishDraft(
    name: name,
    price: price,
    reason: reason,
    kind: WishKind.need,
    waitDays: waitDays,
  );

  test('adds, edits and deletes without touching transactions', () async {
    expect(await presenter.save(draft(name: ' Phone ')), isTrue);
    await pumpEventQueue();
    final phone = presenter.state.wishes!.last;
    expect(phone.name, 'Phone');
    expect(phone.addedOn, today);
    await presenter.save(draft(waitDays: 30), wish: phone);
    await presenter.delete('chair');
    await pumpEventQueue();
    expect(presenter.state.wishes!.single.readyOn, DateTime(2027, 1, 23));
    expect(effects, isEmpty);
  });

  test('skipping counts the price and adds no transaction', () async {
    expect(await presenter.skip(chair()), isTrue);
    await pumpEventQueue();
    expect(unspentTotal(presenter.state.wishes!), 9000);
    expect(transactions.stored, isEmpty);
    expect(effects, isEmpty);
  });

  test('buying adds a transaction', () async {
    expect(await buy(chair()), isTrue);
    await pumpEventQueue();
    expect(transactions.stored.values.single.amount, 8000);
    expect(chair().status, WishStatus.bought);
    expect(effects.single, isA<DataChanged>());
  });

  test('keeps the mood, the day and the answer, which can change', () async {
    repository.put('sofa', mood: WishMood.sad);
    await presenter.reload();
    await buy(presenter.state.find('sofa')!);
    effects.clear();
    expect(await presenter.review('sofa', WishWorth.no), isTrue);
    expect(await presenter.review('sofa', WishWorth.yes), isTrue);
    await pumpEventQueue();
    final sofa = presenter.state.find('sofa')!;
    expect((sofa.mood, sofa.worth), (WishMood.sad, WishWorth.yes));
    expect((sofa.boughtOn, sofa.paid), (today, 8000));
    expect(effects, isEmpty);
    repository.changeError = const AppFailure('offline');
    expect(await presenter.review('sofa', WishWorth.no), isFalse);
    expect(presenter.state.error, 'offline');
  });

  test('buying and skipping delete the goal only when asked', () async {
    final savings = FakeSavingsRepository();
    final linked = FakeWishlistRepository(transactions, savings);
    for (final id in ['a', 'b', 'c', 'd']) {
      linked.put(id);
      await savings.addGoalForWish(id, name: id, target: 9000);
    }
    final presenter = WishlistPresenter(linked, now: () => today);
    addTearDown(presenter.dispose);
    await presenter.setAccount('a');
    Wish wish(String id) => presenter.state.find(id)!;
    Future<bool> buy(String id, {bool deleteGoal = false}) => presenter.buy(
      wish(id),
      categoryId: 'food',
      amount: 1,
      boughtOn: today,
      deleteGoal: deleteGoal,
    );
    expect(await presenter.skip(wish('a'), deleteGoal: true), isTrue);
    expect(await presenter.skip(wish('b')), isTrue);
    expect(await buy('c', deleteGoal: true), isTrue);
    expect(await buy('d'), isTrue);
    expect(savings.goals.keys, ['b', 'd']);
    expect(savings.wishIds, isEmpty, reason: 'they are ordinary goals now');
  });

  test('nothing can be decided before the wait is over', () async {
    repository.put('new', addedOn: DateTime(2026, 12, 18));
    await presenter.reload();
    final wish = presenter.state.find('new')!;
    expect(await buy(wish), isFalse);
    expect(await presenter.skip(wish), isFalse);
    expect(presenter.state.error, contains('not over'));
    expect(repository.changes, isEmpty);
  });

  test('retrying after a lost reply buys once', () async {
    final wish = chair();
    presenter.beginEditing();
    repository
      ..changeError = const AppFailure('offline')
      ..loseReply = true;
    expect(await buy(wish), isFalse);
    repository
      ..changeError = null
      ..loseReply = false;
    expect(await buy(wish, amount: 8500), isTrue);
    expect(transactions.stored.values.single.amount, 8500);
  });

  test('an item decided elsewhere is refused', () async {
    final seen = chair();
    repository.put('chair', status: WishStatus.skipped);
    expect(await buy(seen), isFalse);
    expect(presenter.state.error, contains('already bought'));
    expect(transactions.stored, isEmpty);
  });

  test('invalid input never reaches the repository', () async {
    await presenter.save(draft(name: ' '));
    await presenter.save(draft(price: 0));
    await presenter.save(draft(reason: 'a' * 201));
    await presenter.save(draft(waitDays: 0));
    await buy(chair(), amount: 0);
    await buy(chair(), categoryId: '');
    await buy(chair(), on: DateTime(2026, 12, 25));
    expect(repository.changes, isEmpty);
    expect(presenter.state.error, contains('today'));
  });

  test('a second change is ignored while saving', () async {
    repository.changeGate = Completer();
    final first = buy(chair());
    expect(await presenter.skip(chair()), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, ['buy chair']);
  });

  test('a failed refresh keeps the items', () async {
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.wishes, hasLength(1));
    expect(presenter.state.loadError, 'offline');
  });

  test("one user's items never reach the next user", () async {
    final slow = repository.loadGate = repository.changeGate = Completer();
    final reload = presenter.reload();
    final buying = buy(chair());
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(await buying, isFalse);
    expect(presenter.state.wishes, isNull);
    expect(effects, isEmpty);
  });

  test('a copy can be seen, but not changed, until they load', () async {
    final at = DateTime(2026, 12, 20, 9, 5), now = DateTime(2026, 12, 24);
    final copy = FakeSavedCopy<Loaded<List<Wish>>>();
    void keep() => copy
      ..owner = 'a'
      ..value = Loaded([
        Wish(
          id: 'old',
          name: 'Old',
          price: 1,
          kind: WishKind.want,
          addedOn: at,
          waitDays: 7,
        ),
      ], at);
    keep();
    final offline = WishlistPresenter(repository, now: () => now, copy: copy);
    addTearDown(offline.dispose);
    repository.loadError = const OfflineFailure();
    await offline.setAccount('a');
    await pumpEventQueue();
    expect(offline.state.wishes!.single.id, 'old');
    expect((offline.state.stale, offline.state.updatedAt), (true, at));
    expect(await offline.delete('old'), isFalse);
    expect(offline.state.error, viewOnlyMessage);
    expect(repository.changes, isEmpty);

    repository.loadError = null;
    await offline.reload();
    expect(offline.state.wishes!.single.id, isNot('old'));
    expect((offline.state.stale, offline.state.updatedAt), (false, now));
    expect(copy.value!.value.single.id, offline.state.wishes!.single.id);
    expect(copy.value!.at, now);

    repository.loadError = const OfflineFailure();
    await offline.setAccount('other');
    await pumpEventQueue();
    expect(offline.state.wishes, isNull);
    await offline.setAccount(null);
    expect(copy.value, isNull);

    // A copy that is read late does not replace what loaded.
    keep();
    repository.loadError = null;
    final slow = copy.gate = Completer();
    await offline.setAccount('a');
    slow.complete();
    await pumpEventQueue();
    expect(offline.state.fromCopy, isFalse);
    expect(offline.state.wishes!.single.id, isNot('old'));
  });
}
