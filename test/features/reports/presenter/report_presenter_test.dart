import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/reports/presenter/report_presenter.dart';

import '../../../support/fake_report_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeReportRepository repository;
  late ReportPresenter presenter;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 3, 31);
    transactions = FakeTransactionRepository()
      ..put(testTransaction('t', amount: 500, date: DateTime(2026, 3, 1)));
    repository = FakeReportRepository(transactions);
    presenter = ReportPresenter(repository, now: () => now)..setAccount('a');
  });
  tearDown(() => presenter.dispose());

  test('loads only when opened, covering six months across a year', () async {
    expect(repository.loads, isEmpty);
    await presenter.setVisible(true);
    expect(repository.loads.single, [
      DateTime(2025, 10),
      DateTime(2025, 11),
      DateTime(2025, 12),
      DateTime(2026),
      DateTime(2026, 2),
      DateTime(2026, 3),
    ]);
    expect(presenter.state.report!.months.last.spending, 500);
  });

  test('reopening reloads only after a change or a new month', () async {
    await presenter.setVisible(true);
    await presenter.setVisible(false);
    await presenter.setVisible(true);
    expect(repository.loads, hasLength(1));
    await presenter.setVisible(false);
    await presenter.invalidate();
    expect(repository.loads, hasLength(1));
    await presenter.setVisible(true);
    expect(repository.loads, hasLength(2));
    await presenter.setVisible(false);
    now = DateTime(2026, 4);
    await presenter.setVisible(true);
    expect(repository.loads.last.last, DateTime(2026, 4));
  });

  test('a change during loading is not missed', () async {
    repository.gate = Completer();
    final load = presenter.setVisible(true);
    await presenter.setVisible(false);
    await presenter.invalidate();
    repository.gate!.complete();
    await load;
    await presenter.setVisible(true);
    expect(repository.loads, hasLength(2));
  });

  test('switches to twelve months', () async {
    await presenter.setVisible(true);
    await presenter.showMonths(12);
    expect(presenter.state.report!.months, hasLength(12));
    expect(repository.loads.last.first, DateTime(2025, 4));
  });

  test('a failure can be retried by reopening the tab', () async {
    repository.error = const AppFailure('offline');
    await presenter.setVisible(true);
    expect(presenter.state.error, 'offline');
    repository.error = null;
    await presenter.setVisible(true);
    expect(presenter.state.error, isNull);
    expect(presenter.state.report, isNotNull);
  });

  test('a slow result for another period is ignored', () async {
    repository.gate = Completer();
    final slow = presenter.setVisible(true);
    final gate = repository.gate!;
    repository.gate = null;
    await presenter.showMonths(12);
    gate.complete();
    await slow;
    expect(presenter.state.report!.months, hasLength(12));
  });

  test("one user's report never reaches the next user", () async {
    repository.gate = Completer();
    final load = presenter.setVisible(true);
    presenter.setAccount('b');
    repository.gate!.complete();
    await load;
    expect(presenter.state.report, isNull);
  });
}
