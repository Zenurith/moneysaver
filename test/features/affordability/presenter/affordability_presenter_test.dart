import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/affordability/model/affordability.dart';
import 'package:pratical/features/affordability/presenter/affordability_presenter.dart';

import '../../../support/fake_report_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  const draft = AffordabilityDraft(
    income: 500000,
    livingCosts: 100000,
    repayments: 0,
    instalment: 50000,
  );
  late FakeReportRepository repository;
  late AffordabilityPresenter presenter;
  setUp(() {
    final transactions = FakeTransactionRepository()
      ..put(testTransaction('a', amount: 500, date: DateTime(2026, 1, 5)))
      ..put(testTransaction('b', amount: 1500, date: DateTime(2026, 2, 5)))
      ..put(testTransaction('c', amount: 9000, date: DateTime(2026, 3, 5)));
    repository = FakeReportRepository(transactions);
    presenter = AffordabilityPresenter(
      repository,
      now: () => DateTime(2026, 3, 31),
    )..setAccount('a');
  });
  tearDown(() => presenter.dispose());

  test('starts with averages of full months', () async {
    await presenter.open();
    expect(presenter.state.averageSpending, 1000);
    expect(presenter.state.averageIncome, 0);
    expect(repository.loads.single.first, DateTime(2025, 10));
  });

  test('works without the averages', () async {
    repository.error = const AppFailure('offline');
    await presenter.open();
    expect(presenter.state.loadError, 'offline');
    expect(presenter.check(draft), isTrue);
    expect(presenter.state.result!.risk, RiskLevel.low);
  });

  test('refuses amounts that cannot be worked out', () async {
    await presenter.open();
    presenter.check(draft);
    expect(
      presenter.check(
        const AffordabilityDraft(
          income: 0,
          livingCosts: 0,
          repayments: 0,
          instalment: 1,
        ),
      ),
      isFalse,
    );
    expect(presenter.state.error, isNotNull);
    expect(presenter.state.result, isNull);
  });

  test('opening again clears the last result', () async {
    await presenter.open();
    presenter.check(draft);
    await presenter.open();
    expect(presenter.state.result, isNull);
  });

  test("one user's figures never reach the next user", () async {
    await presenter.open();
    presenter.check(draft);
    repository.gate = Completer();
    final load = presenter.open();
    presenter.setAccount('b');
    repository.gate!.complete();
    await load;
    expect(presenter.state.averageSpending, isNull);
    expect(presenter.state.result, isNull);
    presenter.setAccount(null);
    expect(presenter.check(draft), isFalse);
  });
}
