import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/transactions/presenter/recent_choices_presenter.dart';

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
}
