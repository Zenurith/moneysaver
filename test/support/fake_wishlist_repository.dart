import 'dart:async';

import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/features/wishlist/model/wishlist_repository.dart';

import 'fake_savings_repository.dart';
import 'fake_transaction_repository.dart';

/// Keeps wishlist items in memory. Buying adds to the fake transactions.
class FakeWishlistRepository implements WishlistRepository {
  final FakeTransactionRepository transactions;

  /// Give it to change the goals of items like the database does.
  final FakeSavingsRepository? savings;
  FakeWishlistRepository(this.transactions, [this.savings]);
  final wishes = <String, Wish>{};
  final purchases = <String, String>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  /// Ready to decide on 24 December 2026 unless [addedOn] is later.
  void put(
    String id, {
    int price = 9000,
    DateTime? addedOn,
    String reason = '',
    WishStatus status = WishStatus.waiting,
    WishMood? mood,
    DateTime? boughtOn,
    int? paid,
    WishWorth? worth,
  }) => wishes[id] = Wish(
    id: id,
    name: id,
    price: price,
    reason: reason,
    kind: WishKind.want,
    addedOn: addedOn ?? DateTime(2026, 12, 17),
    waitDays: 7,
    status: status,
    mood: mood,
    boughtOn: boughtOn,
    paid: paid,
    worth: worth,
  );

  void _store(
    String id,
    WishDraft draft,
    DateTime addedOn, {
    WishStatus status = WishStatus.waiting,
    DateTime? boughtOn,
    int? paid,
    WishWorth? worth,
  }) => wishes[id] = Wish(
    id: id,
    name: draft.name,
    price: draft.price,
    reason: draft.reason,
    kind: draft.kind,
    addedOn: addedOn,
    waitDays: draft.waitDays,
    status: status,
    mood: draft.mood,
    boughtOn: boughtOn,
    paid: paid,
    worth: worth,
  );

  void _decide(
    String id,
    WishStatus status, {
    DateTime? boughtOn,
    int? paid,
    WishWorth? worth,
  }) {
    final wish = wishes[id]!;
    _store(
      id,
      WishDraft(
        name: wish.name,
        price: wish.price,
        reason: wish.reason,
        kind: wish.kind,
        waitDays: wish.waitDays,
        mood: wish.mood,
      ),
      wish.addedOn,
      status: status,
      boughtOn: boughtOn ?? wish.boughtOn,
      paid: paid ?? wish.paid,
      worth: worth,
    );
  }

  @override
  Future<List<Wish>> load() async {
    final result = [...wishes.values], error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  Future<void> _change(String name, void Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  @override
  Future<void> add(String id, WishDraft draft, {required DateTime addedOn}) =>
      _change('add', () => _store(id, draft, addedOn));
  @override
  Future<void> update(String id, WishDraft draft) => _change('update $id', () {
    _store(id, draft, wishes[id]!.addedOn);
    final goal = savings?.goals[id];
    if (goal == null || savings!.wishIds[id] == null) return;
    savings!.goals[id] = SavingsGoalDraft(
      name: goal.name,
      target: draft.price,
      targetDate: goal.targetDate,
    );
  });
  @override
  Future<void> delete(String id) => _change('delete $id', () {
    wishes.remove(id);
    savings?.endWish(id);
  });
  @override
  Future<void> skip(String id, {required bool deleteGoal}) =>
      _change('skip $id', () {
        _decide(id, WishStatus.skipped);
        savings?.endWish(id, deleteGoal: deleteGoal);
      });

  @override
  Future<void> review(String id, WishWorth worth) =>
      _change('review $id', () => _decide(id, WishStatus.bought, worth: worth));

  @override
  Future<void> buy(
    String transactionId,
    String id, {
    required String categoryId,
    required int amount,
    required DateTime boughtOn,
    String? moneyAccountId,
    required bool deleteGoal,
  }) => _change('buy $id', () {
    if (purchases[id] != transactionId &&
        wishes[id]?.status != WishStatus.waiting) {
      throw const AppFailure('This item was already bought');
    }
    purchases[id] = transactionId;
    transactions.put(
      testTransaction(
        transactionId,
        categoryId: categoryId,
        amount: amount,
        date: boughtOn,
        note: wishes[id]!.name,
        moneyAccountId: moneyAccountId,
      ),
    );
    _decide(id, WishStatus.bought, boughtOn: boughtOn, paid: amount);
    savings?.endWish(id, deleteGoal: deleteGoal);
  });
}
