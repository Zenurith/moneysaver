import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/budgets/presenter/budget_presenter.dart';

import '../../../support/fake_budget_repository.dart';
import '../../../support/fake_device.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeBudgetRepository repository;
  late BudgetPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    repository = FakeBudgetRepository(
      FakeTransactionRepository()..put(testTransaction('t', amount: 2500)),
    );
    presenter = BudgetPresenter(repository, now: () => DateTime(2026, 12, 24));
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('a');
  });
  tearDown(() => presenter.dispose());

  Future<bool> add({String? categoryId = 'food', int limit = 10000}) =>
      presenter.save(categoryId: categoryId, limit: limit, alertThreshold: 80);
  List<int> limits() => [
    for (final p in presenter.state.budgets!) p.budget.limit,
  ];

  test('adds a budget to the month on show', () async {
    expect(await add(), isTrue);
    await pumpEventQueue();
    expect(repository.stored.values.single.month, DateTime(2026, 12));
    expect(presenter.state.budgets!.single.spent, 2500);
    expect(effects.single, isA<DataChanged>());
  });

  test('retrying after a lost reply does not create a second one', () async {
    presenter.beginEditing();
    repository
      ..changeError = const AppFailure('offline')
      ..loseReply = true;
    expect(await add(), isFalse);
    repository
      ..changeError = null
      ..loseReply = false;
    expect(await add(limit: 20000), isTrue);
    await pumpEventQueue();
    expect(limits(), [20000]);
  });

  test('edits and deletes', () async {
    repository.put('b', categoryId: 'food');
    await presenter.save(
      id: 'b',
      categoryId: 'food',
      limit: 500,
      alertThreshold: 50,
    );
    await pumpEventQueue();
    expect(limits(), [500]);
    await presenter.delete('b');
    await pumpEventQueue();
    expect(limits(), isEmpty);
    expect(repository.changes, ['update b', 'delete b']);
  });

  test('invalid values never reach the repository', () async {
    expect(await add(limit: 0), isFalse);
    expect(await add(limit: 100000000001), isFalse);
    expect(
      await presenter.save(categoryId: null, limit: 1, alertThreshold: 101),
      isFalse,
    );
    expect(repository.changes, isEmpty);
    expect(presenter.state.error, isNotNull);
  });

  test('copies the previous month, across a new year', () async {
    repository.put('b', categoryId: 'food', limit: 700);
    await presenter.showMonth(DateTime(2027));
    expect(limits(), isEmpty);
    expect(await presenter.copyPreviousMonth(), isTrue);
    await pumpEventQueue();
    expect(limits(), [700]);
  });

  test('explains when there is nothing to copy', () async {
    expect(await presenter.copyPreviousMonth(), isFalse);
    expect(presenter.state.error, contains('November 2026'));
  });

  test('a failed refresh keeps the list and can be retried', () async {
    repository.put('b');
    await presenter.reload();
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(limits(), [10000]);
    expect(presenter.state.loadError, 'offline');
    repository.loadError = null;
    await presenter.reload();
    expect(presenter.state.loadError, isNull);
  });

  test('a second save is ignored while saving', () async {
    repository.changeGate = Completer();
    final first = add();
    expect(await add(), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, ['add']);
  });

  test('a slow result for another month is ignored', () async {
    repository
      ..put('dec', limit: 1)
      ..put('nov', limit: 2, month: DateTime(2026, 11));
    final slow = repository.loadGate = Completer();
    final reload = presenter.reload();
    repository.loadGate = null;
    await presenter.showMonth(DateTime(2026, 11));
    slow.complete();
    await reload;
    expect(limits(), [2]);
  });

  test("one user's budgets never reach the next user", () async {
    repository.put('private');
    final slow = repository.loadGate = Completer();
    final reload = presenter.reload();
    final save = add();
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(await save, isFalse);
    expect(presenter.state.budgets, isNull);
    expect(effects, isEmpty);
  });

  test('a copy of the current month can be seen, but not changed', () async {
    final at = DateTime(2026, 12, 20, 9, 5), today = DateTime(2026, 12, 24);
    final copy = FakeSavedCopy<Loaded<SavedBudgets>>();
    void keep() => copy
      ..owner = 'a'
      ..value = Loaded((
        month: DateTime(2026, 12),
        budgets: const [
          BudgetProgress(
            Budget(id: 'b', categoryId: 'food', limit: 50, alertThreshold: 80),
            10,
          ),
        ],
      ), at);
    keep();
    final offline = BudgetPresenter(repository, now: () => today, copy: copy);
    addTearDown(offline.dispose);
    BudgetState state() => offline.state;
    repository
      ..put('b', categoryId: 'food')
      ..loadError = const OfflineFailure();
    await offline.setAccount('a');
    await pumpEventQueue();
    expect(state().budgets!.single.spent, 10);
    expect((state().stale, state().updatedAt), (true, at));
    expect(await offline.delete('b'), isFalse);
    expect(await offline.copyPreviousMonth(), isFalse);
    expect(state().error, viewOnlyMessage);
    expect(repository.changes, isEmpty);
    await offline.showMonth(DateTime(2026, 11));
    expect(state().budgets, isNull);
    await offline.showMonth(today);
    expect(state().fromCopy, isTrue);

    repository.loadError = null;
    await offline.reload();
    expect((state().stale, state().budgets!.single.spent), (false, 2500));
    await offline.showMonth(DateTime(2026, 11));
    expect(copy.value!.at, today);
    expect(copy.value!.value.month, DateTime(2026, 12));

    repository.loadError = const OfflineFailure();
    await offline.setAccount('other');
    await pumpEventQueue();
    expect(state().budgets, isNull);
    await offline.setAccount(null);
    expect(copy.value, isNull);
    keep();
    repository.loadError = null;
    final slow = copy.gate = Completer();
    await offline.setAccount('a');
    slow.complete();
    await pumpEventQueue();
    expect((state().fromCopy, state().budgets!.single.spent), (false, 2500));
  });
}
