import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/wishlist/presenter/month_money_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_bill_repository.dart';
import '../../../support/fake_budget_repository.dart';
import '../../../support/fake_overview_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeOverviewRepository overview;
  late FakeBillRepository bills;
  late MonthMoneyPresenter presenter;
  setUp(() {
    final transactions = FakeTransactionRepository()
      ..put(testTransaction('pay', type: EntryType.income, amount: 9000))
      ..put(testTransaction('food', amount: 1000))
      ..put(testTransaction('old', amount: 5, date: DateTime(2026, 11, 30)));
    overview = FakeOverviewRepository(transactions);
    bills = FakeBillRepository(transactions)..put('rent', amount: 3000);
    presenter = MonthMoneyPresenter(
      overview,
      FakeBudgetRepository(transactions)..put('all', limit: 4000),
      bills,
      now: () => DateTime(2026, 12, 24, 15, 30),
    )..setAccount('a');
  });
  tearDown(() => presenter.dispose());

  test('loads the current month, only when asked', () async {
    expect(overview.loads, 0);
    await presenter.reload();
    final money = presenter.state.money!;
    expect(money.left, 5000);
    expect(money.overBudget(null, 3500), 500);
  });

  test('a failure drops old figures', () async {
    await presenter.reload();
    bills.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.money, isNull);
    expect(presenter.state.error, 'offline');
  });

  test("one user's figures never reach the next user", () async {
    overview.gate = Completer();
    final loading = presenter.reload();
    presenter.setAccount('b');
    overview.gate!.complete();
    await loading;
    expect(presenter.state.money, isNull);
    presenter.setAccount(null);
    await presenter.reload();
    expect(overview.loads, 1);
  });
}
