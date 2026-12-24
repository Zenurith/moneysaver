import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/overview/presenter/overview_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_overview_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeOverviewRepository repository;
  late OverviewPresenter presenter;
  setUp(() {
    transactions = FakeTransactionRepository()
      ..put(testTransaction('a', amount: 1000))
      ..put(testTransaction('b', amount: 550))
      ..put(testTransaction('c', categoryId: 'bills', amount: 9000))
      ..put(
        testTransaction(
          'd',
          type: EntryType.income,
          categoryId: 'salary',
          amount: 10000,
        ),
      )
      ..put(testTransaction('nov', amount: 7, date: DateTime(2026, 11, 30)));
    repository = FakeOverviewRepository(transactions);
    presenter = OverviewPresenter(
      repository,
      now: () => DateTime(2026, 12, 24),
    );
  });
  tearDown(() => presenter.dispose());

  test('summarises the current month', () async {
    await presenter.setAccount('a');
    final summary = presenter.state.summary!;
    expect(summary.income, 10000);
    expect(summary.spending, 10550);
    expect(summary.left, -550);
    expect(
      [for (final t in summary.spendingByCategory) (t.categoryId, t.amount)],
      [('bills', 9000), ('food', 1550)],
    );
  });

  test('keeps the old figures, marked as old, until a month loads', () async {
    await presenter.setAccount('a');
    final change = presenter.showMonth(DateTime(2026, 11, 15));
    expect(presenter.state.month, DateTime(2026, 11));
    expect(presenter.state.summary!.spending, 10550);
    expect(presenter.state.outdated, isTrue);
    await change;
    expect(presenter.state.outdated, isFalse);
    expect(presenter.state.summary!.spending, 7);
  });

  test('a failed refresh keeps the figures and can be retried', () async {
    await presenter.setAccount('a');
    repository.error = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.summary, isNotNull);
    expect(presenter.state.error, 'offline');
    repository.error = null;
    await presenter.reload();
    expect(presenter.state.error, isNull);
  });

  test('figures of another month go when the chosen one fails', () async {
    await presenter.setAccount('a');
    repository.error = const AppFailure('offline');
    await presenter.showMonth(DateTime(2026, 11));
    expect(presenter.state.summary, isNull);
    expect(presenter.state.error, 'offline');
  });

  test('a slow result for another month is ignored', () async {
    await presenter.setAccount('a');
    final slow = repository.gate = Completer();
    final reload = presenter.reload();
    repository.gate = null;
    await presenter.showMonth(DateTime(2026, 11));
    slow.complete();
    await reload;
    expect(presenter.state.summary!.spending, 7);
  });

  test("a late result never shows after the user signs out", () async {
    await presenter.setAccount('a');
    final slow = repository.gate = Completer();
    final reload = presenter.reload();
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(presenter.state.summary, isNull);
    await presenter.reload();
    expect(repository.loads, 2);
  });
}
