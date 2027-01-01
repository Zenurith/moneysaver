import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/savings/presenter/savings_presenter.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_savings_repository.dart';

void main() {
  final today = DateTime(2026, 12, 24);
  late FakeSavingsRepository repository;
  late SavingsPresenter presenter;
  setUp(() async {
    repository = FakeSavingsRepository()..put('trip', saved: 5000);
    presenter = SavingsPresenter(repository, now: () => today);
    await presenter.setAccount('a');
  });
  tearDown(() => presenter.dispose());

  Future<bool> add(int amount, [SavingsType type = SavingsType.deposit]) =>
      presenter.addEntry(type, amount, today);

  test('adds, edits and deletes a goal', () async {
    const draft = SavingsGoalDraft(name: ' Laptop ', target: 300000);
    expect(await presenter.saveGoal(draft), isTrue);
    await pumpEventQueue();
    expect(presenter.state.goals!.last.name, 'Laptop');
    final id = presenter.state.goals!.last.id;
    await presenter.saveGoal(
      const SavingsGoalDraft(name: 'Phone', target: 1),
      id: id,
    );
    await presenter.deleteGoal('trip');
    await pumpEventQueue();
    expect(presenter.state.goals!.single.name, 'Phone');
  });

  test(
    'starts one goal for a wishlist item, also after a lost reply',
    () async {
      Future<bool> start() =>
          presenter.saveForWish('bike', name: 'Bike', price: 9000);
      repository
        ..loseReply = true
        ..changeError = const AppFailure('offline');
      expect(await start(), isFalse);
      repository
        ..loseReply = false
        ..changeError = null;
      expect(await start(), isTrue);
      await pumpEventQueue();
      expect(presenter.state.goals, hasLength(2));
      final goal = presenter.state.goalFor('bike')!;
      expect((goal.name, goal.target), ('Bike', 9000));
      expect(presenter.state.goalFor('trip'), isNull);
    },
  );

  test('money in and out changes the total and history', () async {
    await presenter.openGoal('trip');
    expect(presenter.state.entries, hasLength(1));
    expect(await add(2000), isTrue);
    expect(await add(500, SavingsType.withdrawal), isTrue);
    await pumpEventQueue();
    expect(presenter.state.openGoal!.saved, 6500);
    expect(presenter.state.totalSaved, 6500);
    expect(presenter.state.entries, hasLength(3));
  });

  test('says when a deposit completes the goal, and only then', () async {
    repository.put('trip', target: 10000, saved: 5000);
    final reached = <GoalReached>[];
    presenter.effects.listen((effect) {
      if (effect is GoalReached) reached.add(effect);
    });
    await presenter.openGoal('trip');
    await add(4999);
    await pumpEventQueue();
    expect(reached, isEmpty);
    await add(1);
    await pumpEventQueue();
    expect(reached.single.saved, 10000);
    await add(1);
    await pumpEventQueue();
    expect(reached, hasLength(1));
  });

  test('does not celebrate if money was taken out elsewhere', () async {
    repository.put('trip', target: 10000, saved: 5000);
    var reached = 0;
    presenter.effects.listen((effect) {
      if (effect is GoalReached) reached++;
    });
    await presenter.openGoal('trip');
    repository.put('trip', target: 10000, saved: 1000);
    await add(5000);
    await pumpEventQueue();
    expect(reached, 0);
  });

  test('reports a refused withdrawal', () async {
    await presenter.openGoal('trip');
    expect(await add(5001, SavingsType.withdrawal), isFalse);
    expect(presenter.state.error, contains('more than you have saved'));
    expect(presenter.state.saving, isFalse);
    presenter.beginEditing();
    expect(presenter.state.error, isNull);
  });

  test('retrying after a lost reply counts the money once', () async {
    await presenter.openGoal('trip');
    presenter.beginEditing();
    repository
      ..changeError = const AppFailure('offline')
      ..loseReply = true;
    expect(await add(1000), isFalse);
    repository
      ..changeError = null
      ..loseReply = false;
    expect(await add(1000), isTrue);
    expect(repository.saved('trip'), 6000);
  });

  test('invalid input never reaches the repository', () async {
    expect(await add(100), isFalse, reason: 'no goal is open');
    await presenter.openGoal('trip');
    await add(0);
    await presenter.saveGoal(const SavingsGoalDraft(name: ' ', target: 1));
    await presenter.saveGoal(const SavingsGoalDraft(name: 'x', target: 0));
    expect(repository.changes, isEmpty);
    expect(presenter.state.error, isNotNull);
  });

  test('a second change is ignored while saving', () async {
    await presenter.openGoal('trip');
    repository.changeGate = Completer();
    final first = add(100);
    expect(await add(100), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, ['addEntry']);
  });

  test("another goal's slow history is ignored", () async {
    repository.put('car');
    final slow = repository.loadGate = Completer();
    final first = presenter.openGoal('trip');
    repository.loadGate = null;
    await presenter.openGoal('car');
    slow.complete();
    await first;
    expect(presenter.state.entries, isEmpty);
  });

  test('a failed refresh keeps the goals', () async {
    repository.loadError = const AppFailure('offline');
    await presenter.openGoal('trip');
    expect(presenter.state.goals, hasLength(1));
    expect(presenter.state.loadError, 'offline');
    repository.loadError = null;
    await presenter.reload();
    expect(presenter.state.loadError, isNull);
    expect(presenter.state.entries, hasLength(1));
  });

  test("one user's goals never reach the next user", () async {
    await presenter.openGoal('trip');
    final slow = repository.loadGate = Completer();
    repository.changeGate = slow;
    final reload = presenter.reload();
    final save = add(100);
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(await save, isFalse);
    expect(presenter.state.goals, isNull);
    expect(presenter.state.openGoalId, isNull);
  });

  test('a copy can be seen, but not changed, until they load', () async {
    final at = DateTime(2026, 12, 20, 9, 5), now = DateTime(2026, 12, 24);
    final copy = FakeSavedCopy<Loaded<List<SavingsGoal>>>();
    void keep() => copy
      ..owner = 'a'
      ..value = Loaded([
        const SavingsGoal(id: 'old', name: 'Old', target: 100),
      ], at);
    keep();
    final offline = SavingsPresenter(repository, now: () => now, copy: copy);
    addTearDown(offline.dispose);
    repository.loadError = const OfflineFailure();
    await offline.setAccount('a');
    await pumpEventQueue();
    expect(offline.state.goals!.single.id, 'old');
    expect((offline.state.stale, offline.state.updatedAt), (true, at));
    expect(await offline.deleteGoal('old'), isFalse);
    expect(offline.state.error, viewOnlyMessage);
    expect(repository.changes, isEmpty);
    await offline.openGoal('old');
    expect((offline.state.fromCopy, offline.state.updatedAt), (true, at));

    repository.loadError = null;
    await offline.reload();
    expect(offline.state.goals!.single.id, isNot('old'));
    expect((offline.state.stale, offline.state.updatedAt), (false, now));
    expect(copy.value!.value.single.id, offline.state.goals!.single.id);
    expect(copy.value!.at, now);

    repository.loadError = const OfflineFailure();
    await offline.setAccount('other');
    await pumpEventQueue();
    expect(offline.state.goals, isNull);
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
    expect(offline.state.goals!.single.id, isNot('old'));
  });
}
