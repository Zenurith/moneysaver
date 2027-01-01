import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/overview/presenter/overview_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_overview_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeOverviewRepository repository;
  late OverviewPresenter presenter;
  late FakeSavedCopy<Loaded<SavedMonth>> copy;
  late DateTime now;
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
    copy = FakeSavedCopy();
    now = DateTime(2026, 12, 24);
    presenter = OverviewPresenter(repository, now: () => now, copy: copy);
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

  group('the copy on this device', () {
    final at = DateTime(2026, 12, 20, 9, 5);
    void keep(DateTime month) => copy
      ..owner = 'a'
      ..value = Loaded((
        month: month,
        summary: MonthSummary(totals: const [], recent: const []),
      ), at);

    test('keeps the current month only, until signing out', () async {
      await presenter.setAccount('a');
      await presenter.showMonth(DateTime(2026, 11));
      expect(copy.value!.value.month, DateTime(2026, 12));
      expect(copy.value!.value.summary.spending, 10550);
      expect(copy.value!.at, now);
      expect(presenter.state.stale, isFalse);
      await presenter.setAccount(null);
      expect(copy.value, isNull);
    });

    test('shows when nothing loads, with its time', () async {
      keep(DateTime(2026, 12));
      repository.error = const OfflineFailure();
      await presenter.setAccount('a');
      await pumpEventQueue();
      expect(presenter.state.fromCopy, isTrue);
      expect(presenter.state.stale, isTrue);
      expect(presenter.state.updatedAt, at);
      expect(presenter.state.error, isNotNull);
      repository.error = null;
      await presenter.reload();
      expect(presenter.state.fromCopy, isFalse);
      expect(presenter.state.stale, isFalse);
      expect(presenter.state.updatedAt, now);
      expect(presenter.state.summary!.spending, 10550);
    });

    test('never shows for another month, but can be gone back to', () async {
      now = DateTime(2027, 1, 1);
      keep(DateTime(2026, 12));
      repository.error = const OfflineFailure();
      await presenter.setAccount('a');
      await pumpEventQueue();
      expect(presenter.state.summary, isNull);
      await presenter.showMonth(DateTime(2026, 12));
      expect(presenter.state.fromCopy, isTrue);
      await presenter.showMonth(DateTime(2026, 11));
      expect(presenter.state.summary, isNull);
      expect(presenter.state.fromCopy, isFalse);
    });

    test('never reaches another user or replaces what loaded', () async {
      keep(DateTime(2026, 12));
      repository.error = const OfflineFailure();
      await presenter.setAccount('b');
      await pumpEventQueue();
      expect(presenter.state.summary, isNull);
      repository.error = null;
      keep(DateTime(2026, 12));
      final slow = copy.gate = Completer();
      await presenter.setAccount('a');
      slow.complete();
      await pumpEventQueue();
      expect(presenter.state.fromCopy, isFalse);
      expect(presenter.state.summary!.spending, 10550);
    });
  });
}
