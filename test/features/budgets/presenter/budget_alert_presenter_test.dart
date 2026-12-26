import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/budgets/presenter/budget_alert_presenter.dart';

import '../../../support/fake_budget_repository.dart';
import '../../../support/fake_reminder_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBudgetRepository budgets;
  late FakeReminderRepository phone;
  late BudgetAlertPresenter presenter;
  late DateTime now;
  const names = {'food': 'Food'};
  const near = 'You have reached 80% of your Food budget';
  const over = 'You are over your Food budget';

  BudgetAlertPresenter create() =>
      BudgetAlertPresenter(budgets, phone, now: () => now);
  setUp(() {
    now = DateTime(2026, 12, 24, 15);
    transactions = FakeTransactionRepository();
    // A limit of 100.00 with a warning at 80%.
    budgets = FakeBudgetRepository(transactions)..put('b', categoryId: 'food');
    phone = FakeReminderRepository();
    presenter = create();
  });
  tearDown(() => presenter.dispose());

  Future<void> start([BudgetAlertPresenter? other]) async {
    final target = other ?? presenter;
    await target.setEnabled(true);
    await target.setAccount('a');
    await target.setCategoryNames(names);
  }

  Future<void> spend(int amount) {
    transactions.put(testTransaction('t', amount: amount));
    return presenter.check();
  }

  test('alerts once at the warning level and once over the limit', () async {
    await start();
    await spend(7999);
    expect(phone.alerts, isEmpty);
    await spend(8000);
    await spend(9000);
    expect(phone.alerts, [near]);
    await spend(10001);
    await spend(12000);
    expect(phone.alerts, [near, over]);
    expect(phone.visibleAlerts, {'b': over});
  });

  test('going straight over gives one alert', () async {
    await start();
    await spend(20000);
    expect(phone.alerts, [over]);
  });

  test('names the budget for all spending', () async {
    budgets
      ..stored.clear()
      ..put('all', alertThreshold: 50);
    await start();
    await spend(5000);
    await spend(10001);
    expect(phone.alerts, [
      'You have reached 50% of your budget for all spending',
      'You are over your budget for all spending',
    ]);
  });

  test('a correction hides the alert, and crossing again repeats it', () async {
    await start();
    await spend(8000);
    await spend(100);
    expect(phone.visibleAlerts, isEmpty);
    await spend(8000);
    expect(phone.alerts, [near, near]);
  });

  test('does not repeat after the app restarts', () async {
    await start();
    await spend(8000);
    final restarted = create();
    addTearDown(restarted.dispose);
    await start(restarted);
    expect(phone.alerts, [near]);
    expect(phone.visibleAlerts, isNotEmpty);
  });

  test('only the current month counts, and a new month starts fresh', () async {
    budgets.put(
      'january',
      categoryId: 'food',
      limit: 1,
      month: DateTime(2027, 1),
    );
    await start();
    await spend(8000);
    expect(phone.alerts, [near]);
    now = DateTime(2027, 1, 1);
    await presenter.check();
    expect(phone.alerts, [near]);
    expect(phone.visibleAlerts, isEmpty);
    expect(presenter.state, isEmpty);
  });

  test('does nothing while off, then catches up when turned on', () async {
    await presenter.setAccount('a');
    await presenter.setCategoryNames(names);
    await spend(8000);
    expect(phone.alerts, isEmpty);
    await presenter.setEnabled(true);
    expect(phone.alerts, [near]);
  });

  test('waits for the category names', () async {
    transactions.put(testTransaction('t', amount: 8000));
    await presenter.setEnabled(true);
    await presenter.setAccount('a');
    expect(phone.alerts, isEmpty);
    await presenter.setCategoryNames(names);
    expect(phone.alerts, [near]);
  });

  test('still comes once a blocked phone allows it', () async {
    phone.permission = false;
    await start();
    await spend(8000);
    expect(phone.alerts, isEmpty);
    phone.permission = true;
    await presenter.check();
    expect(phone.alerts, [near]);
  });

  test('a failure is tried again on the next change', () async {
    await start();
    budgets.loadError = Exception('offline');
    await spend(8000);
    budgets.loadError = null;
    phone.error = Exception('raw');
    await presenter.check();
    expect(phone.alerts, isEmpty);
    phone.error = null;
    await presenter.check();
    expect(phone.alerts, [near]);
  });

  test('changes during a check do not alert twice', () async {
    await start();
    budgets.loadGate = Completer();
    final first = spend(8000);
    unawaited(presenter.check());
    unawaited(presenter.check());
    budgets.loadGate!.complete();
    await first;
    expect(phone.alerts, [near]);
  });

  test('signing out drops a check under way and hides alerts', () async {
    await start();
    budgets.loadGate = Completer();
    final check = spend(8000);
    await pumpEventQueue();
    unawaited(presenter.setAccount(null));
    budgets.loadGate!.complete();
    await check;
    expect(phone.alerts, isEmpty);

    budgets.loadGate = null;
    phone.alertGate = Completer();
    final again = start();
    await pumpEventQueue();
    unawaited(presenter.setAccount(null));
    phone.alertGate!.complete();
    await again;
    await pumpEventQueue();
    expect(phone.visibleAlerts, isEmpty);
    expect(presenter.state, isNull);
    expect(phone.levels, isEmpty);
  });

  test('another account does not inherit the levels', () async {
    phone.levels['a'] = {'b': BudgetStatus.over};
    transactions.put(testTransaction('t', amount: 20000));
    await presenter.setEnabled(true);
    await presenter.setAccount('other');
    await presenter.setCategoryNames(names);
    expect(phone.alerts, [over]);
  });

  test('does nothing on unsupported devices', () async {
    phone.supported = false;
    await start();
    await spend(8000);
    expect(phone.alerts, isEmpty);
  });
}
