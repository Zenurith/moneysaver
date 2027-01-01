import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/presenter/recent_choices_presenter.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository repository;
  late RecentChoicesPresenter presenter;
  setUp(() {
    repository = FakeTransactionRepository()
      ..put(testTransaction('a', categoryId: 'bills'))
      ..put(testTransaction('b', date: DateTime(2026, 11, 2)))
      ..put(testTransaction('c', date: DateTime(2026, 11)))
      ..put(testTransaction('d', categoryId: 'pets', date: DateTime(2026, 10)));
    presenter = RecentChoicesPresenter(repository);
  });
  tearDown(() => presenter.dispose());

  test('ranks by use, then by the latest', () async {
    await presenter.setAccount('a');
    expect(presenter.state.categoryIds, ['food', 'bills', 'pets']);
  });

  test('finds the money account used last', () async {
    repository
      ..put(testTransaction('b', moneyAccountId: 'cash'))
      ..put(
        testTransaction('c', moneyAccountId: 'bank', date: DateTime(2026, 11)),
      );
    await presenter.setAccount('a');
    expect(presenter.state.moneyAccountId, 'cash');
    await presenter.setAccount(null);
    expect(presenter.state.moneyAccountId, isNull);
  });

  test('keeps the latest transactions, until signing out', () async {
    await presenter.setAccount('a');
    expect(presenter.state.transactions.map((t) => t.id), ['a', 'b', 'c', 'd']);
    await presenter.setAccount(null);
    expect(presenter.state.transactions, isEmpty);
  });

  test('a failed load keeps the order', () async {
    await presenter.setAccount('a');
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.categoryIds, hasLength(3));
  });

  test("one user's categories never reach the next user", () async {
    final slow = repository.loadGate = Completer();
    final load = presenter.setAccount('a');
    await presenter.setAccount(null);
    slow.complete();
    await load;
    expect(presenter.state.categoryIds, isEmpty);
  });

  group('a copy', () {
    late FakeSavedCopy<List<Transaction>> copy;
    late RecentChoicesPresenter offline;
    setUp(() {
      copy = FakeSavedCopy()
        ..owner = 'a'
        ..value = [testTransaction('old', categoryId: 'old')];
      repository.loadError = const OfflineFailure();
      offline = RecentChoicesPresenter(repository, copy: copy);
    });
    tearDown(() => offline.dispose());

    test('is used until newer ones load, which replace it', () async {
      await offline.setAccount('a');
      await pumpEventQueue();
      expect(offline.state.categoryIds, ['old']);
      repository.loadError = null;
      await offline.reload();
      expect(offline.state.categoryIds, ['food', 'bills', 'pets']);
      expect(copy.value!.map((t) => t.id), ['a', 'b', 'c', 'd']);
    });

    test('read late does not replace what loaded', () async {
      repository.loadError = null;
      copy.gate = Completer();
      await offline.setAccount('a');
      copy.gate!.complete();
      await pumpEventQueue();
      expect(offline.state.categoryIds, ['food', 'bills', 'pets']);
    });

    test('is never used for another user, and erased at sign-out', () async {
      final slow = copy.gate = Completer();
      final first = offline.setAccount('a');
      await offline.setAccount('b');
      slow.complete();
      await first;
      await pumpEventQueue();
      expect(offline.state.categoryIds, isEmpty);
      await offline.setAccount(null);
      expect(copy.value, isNull);
    });
  });
}
