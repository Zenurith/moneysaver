import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/money_accounts/presenter/account_history_presenter.dart';

import '../../../support/fake_money_account_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository repository;
  late AccountHistoryPresenter presenter;
  setUp(() {
    transactions = FakeTransactionRepository();
    repository = FakeMoneyAccountRepository(transactions)
      ..put('bank')
      ..put('cash');
    for (var i = 0; i < 120; i++) {
      transactions.put(testTransaction('$i', moneyAccountId: 'bank'));
    }
    presenter = AccountHistoryPresenter(repository)..setAccount('user');
  });
  tearDown(() => presenter.dispose());
  int count() => presenter.state.records!.length;

  test('loads page by page, and reloads as much as was shown', () async {
    await presenter.open('bank');
    expect(count(), 50);
    await presenter.loadMore();
    transactions.stored.remove('119');
    await presenter.reload();
    expect(count(), 100);
    expect(repository.historyLoads.last.limit, 100);
    await presenter.loadMore();
    expect(count(), 119);
    expect(presenter.state.hasMore, isFalse);
    await presenter.loadMore();
    expect(repository.historyLoads, hasLength(4), reason: 'nothing left');
  });

  test('a failure keeps what was loaded', () async {
    await presenter.open('bank');
    repository.loadError = const AppFailure('offline');
    await presenter.loadMore();
    expect(presenter.state.loadError, 'offline');
    expect(count(), 50);
    await presenter.reload();
    expect(count(), 50);
    repository.loadError = null;
    await presenter.reload();
    expect(presenter.state.loadError, isNull);
  });

  test('a slow account does not replace the next one', () async {
    final gate = repository.loadGate = Completer();
    final slow = presenter.open('bank');
    repository.loadGate = null;
    await presenter.open('cash');
    gate.complete();
    await slow;
    expect(presenter.state.records, isEmpty);
  });

  test('loads nothing while no account is shown', () async {
    await presenter.reload();
    await presenter.open('bank');
    presenter.close();
    await presenter.reload();
    await presenter.loadMore();
    expect(repository.historyLoads, hasLength(1));
  });

  test("one user's history never reaches the next user", () async {
    repository.loadGate = Completer();
    final load = presenter.open('bank');
    presenter.setAccount('other');
    repository.loadGate!.complete();
    await load;
    expect(presenter.state.records, isNull);
    expect(presenter.state.loading, isFalse);
  });

  test('a late page of another account is not added', () async {
    await presenter.open('bank');
    final slow = repository.loadGate = Completer();
    final more = presenter.loadMore();
    repository.loadGate = null;
    await presenter.open('cash');
    slow.complete();
    await more;
    expect(presenter.state.records, isEmpty);
  });
}
