import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/forecast/presenter/cash_forecast_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_bill_repository.dart';
import '../../../support/fake_money_account_repository.dart';
import '../../../support/fake_report_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository accounts;
  late FakeBillRepository bills;
  late FakeReportRepository reports;
  late CashForecastPresenter presenter;
  setUp(() {
    final november = DateTime(2026, 11, 5);
    transactions = FakeTransactionRepository()
      ..put(
        testTransaction(
          'pay',
          type: EntryType.income,
          amount: 9000,
          date: november,
        ),
      )
      ..put(testTransaction('food', amount: 3000, date: november))
      ..put(testTransaction('rent paid', amount: 2000, date: november));
    accounts = FakeMoneyAccountRepository(transactions)
      ..put('Bank', opening: 6000)
      ..put('Cash', opening: 4000);
    bills = FakeBillRepository(transactions)
      ..put('Rent', amount: 2000, due: DateTime(2027, 1, 5));
    bills.payments['rent paid'] = (billId: 'Rent', dueDate: november);
    reports = FakeReportRepository(transactions);
    presenter = CashForecastPresenter(
      accounts,
      bills,
      reports,
      now: () => DateTime(2026, 12, 21, 15),
    )..setAccount('a');
  });
  tearDown(() => presenter.dispose());

  test('puts accounts, bills and past months together', () async {
    expect(reports.loads, isEmpty, reason: 'only when asked');
    await presenter.reload();
    expect(reports.loads.single.first, DateTime(2026, 9));
    final forecast = presenter.state.forecast!;
    expect(forecast.thisMonth.start, 10000);
    expect(forecast.thisMonth.spending, 1000, reason: 'rent is not usual');
    expect(forecast.thisMonth.bills, 0);
    expect(forecast.nextMonth.bills, 2000);
    // 10000 + 9000 - 1000, then + 9000 - 2000 - 3100.
    expect(forecast.nextMonth.end, 21900);
  });

  test('says what is missing', () async {
    accounts.accounts.clear();
    await presenter.reload();
    expect(presenter.state.needs, ForecastNeeds.accounts);
    accounts.put('Bank');
    transactions.stored.clear();
    await presenter.reload();
    expect(presenter.state.needs, ForecastNeeds.history);
    expect(presenter.state.forecast, isNull);
  });

  test('a failure drops old figures', () async {
    await presenter.reload();
    bills.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.forecast, isNull);
    expect(presenter.state.error, 'offline');
  });

  test("one user's forecast never reaches the next user", () async {
    reports.gate = Completer();
    final loading = presenter.reload();
    presenter.setAccount('b');
    reports.gate!.complete();
    await loading;
    expect(presenter.state.forecast, isNull);
    presenter.setAccount(null);
    await presenter.reload();
    expect(reports.loads, hasLength(1));
  });

  test('counts bills paid in the three full months only', () async {
    for (final (id, day) in [
      ('august', DateTime(2026, 8, 31)),
      ('september', DateTime(2026, 9)),
      ('december', DateTime(2026, 12)),
    ]) {
      transactions.put(testTransaction(id, amount: 600, date: day));
      bills.payments[id] = (billId: 'Rent', dueDate: day);
    }
    await presenter.reload();
    // September to November is 5600 spent, of which 2600 through bills. What is
    // left is 3000 in 91 days, for the 31 days of January.
    expect(
      presenter.state.forecast!.nextMonth.spending,
      (3000 * 31 / 91).round(),
    );
  });
}
