import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/money_accounts/presenter/money_account_presenter.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_money_account_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  final today = DateTime(2026, 12, 24);
  late FakeMoneyAccountRepository repository;
  late MoneyAccountPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    repository = FakeMoneyAccountRepository(FakeTransactionRepository())
      ..put('bank')
      ..put('cash', opening: 0, kind: MoneyAccountKind.cash);
    presenter = MoneyAccountPresenter(repository, now: () => today);
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('user');
  });
  tearDown(() => presenter.dispose());

  MoneyAccountDraft draft(String name, {int opening = 0}) => MoneyAccountDraft(
    name: name,
    kind: MoneyAccountKind.ewallet,
    opening: opening,
  );
  Future<bool> move(int amount, {String? to = 'cash', DateTime? date}) =>
      presenter.transfer(
        fromId: 'bank',
        toId: to,
        amount: amount,
        date: date ?? today,
      );
  List<int> balances() => [
    for (final a in presenter.state.accounts!) a.balance,
  ];

  test('adds, edits and deletes an account', () async {
    expect(await presenter.save(draft(' TNG ', opening: 500)), isTrue);
    await pumpEventQueue();
    expect(presenter.state.accounts!.last.name, 'TNG');
    expect(presenter.state.total, 10500);
    await presenter.save(draft('Boost'), id: 'cash');
    expect(effects, everyElement(isA<BalancesChanged>()));
    effects.clear();
    await presenter.delete('bank');
    await pumpEventQueue();
    expect(presenter.state.accounts!.map((a) => a.name), ['Boost', 'TNG']);
    expect(effects.single, isA<DataChanged>());
  });

  test('moving money changes both balances but not the total', () async {
    expect(await move(4000), isTrue);
    await pumpEventQueue();
    expect(balances(), [6000, 4000]);
    expect(presenter.state.total, 10000);
    await presenter.deleteTransfer(repository.transfers.keys.single);
    await pumpEventQueue();
    expect(balances(), [10000, 0]);
  });

  test('a correction makes the balance match, and can be undone', () async {
    expect(await presenter.correct('bank', 9500), isTrue);
    await pumpEventQueue();
    expect(balances(), [9500, 0]);
    final correction = repository.corrections.values.single;
    expect(correction.amount, -500);
    expect(correction.date, today);
    expect(effects.single, isA<BalancesChanged>());
    await presenter.correct('bank', 9500);
    await pumpEventQueue();
    expect(repository.corrections, hasLength(1), reason: 'it matched');
    await presenter.deleteCorrection(correction.id);
    await pumpEventQueue();
    expect(balances(), [10000, 0]);
  });

  test('retrying a correction after a lost reply corrects once', () async {
    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await presenter.correct('bank', 9500), isFalse);
    repository.changeError = null;
    expect(await presenter.correct('bank', 9400), isTrue);
    await pumpEventQueue();
    expect(repository.corrections.values.single.amount, -600);
    expect(balances(), [9400, 0]);
  });

  test('refuses invalid input without saving', () async {
    expect(await presenter.save(draft(' ')), isFalse);
    expect(await presenter.save(draft('A', opening: -1)), isFalse);
    expect(await presenter.correct('bank', -1), isFalse);
    expect(await move(0), isFalse);
    expect(await move(1, to: null), isFalse);
    expect(await move(1, to: 'bank'), isFalse);
    expect(await move(1, date: DateTime(2026, 12, 25)), isFalse);
    expect(presenter.state.error, isNotNull);
    expect(repository.changes, isEmpty);
    presenter.beginEditing();
    expect(presenter.state.error, isNull);
  });

  test('a retry after a lost reply moves the money once', () async {
    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await move(100), isFalse);
    expect(presenter.state.error, 'offline');
    repository.changeError = null;
    expect(await move(100), isTrue);
    expect(repository.transfers, hasLength(1));
  });

  test('a second tap while saving does nothing', () async {
    repository.changeGate = Completer();
    final first = move(100);
    expect(await move(100), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, hasLength(1));
  });

  test('a failed reload keeps the accounts', () async {
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.loadError, 'offline');
    expect(presenter.state.accounts, hasLength(2));
  });

  test("one user's accounts never reach the next user", () async {
    final slow = repository.loadGate = Completer();
    final load = presenter.reload();
    final change = repository.changeGate = Completer();
    final save = presenter.save(draft('Late'));
    await presenter.setAccount(null);
    slow.complete();
    change.complete();
    await load;
    expect(await save, isFalse);
    expect(presenter.state.accounts, isNull);
    expect(presenter.state.saving, isFalse);
  });

  test('a copy can be seen and chosen from, but not changed', () async {
    final at = DateTime(2026, 12, 20, 9, 5);
    final copy = FakeSavedCopy<Loaded<List<MoneyAccount>>>()
      ..owner = 'user'
      ..value = Loaded(const [
        MoneyAccount(
          id: 'bank',
          name: 'Bank',
          kind: MoneyAccountKind.bank,
          opening: 0,
          balance: 777,
        ),
      ], at);
    final offline = MoneyAccountPresenter(
      repository,
      now: () => today,
      copy: copy,
    );
    addTearDown(offline.dispose);
    repository.loadError = const OfflineFailure();
    await offline.setAccount('user');
    await pumpEventQueue();
    expect(offline.state.total, 777);
    expect(offline.state.choices, hasLength(1));
    expect((offline.state.stale, offline.state.updatedAt), (true, at));
    expect(await offline.correct('bank', 5), isFalse);
    expect(await offline.delete('bank'), isFalse);
    expect(offline.state.error, viewOnlyMessage);
    expect(repository.changes, isEmpty);

    repository.loadError = null;
    await offline.reload();
    expect((offline.state.stale, offline.state.fromCopy), (false, false));
    expect(offline.state.total, 10000);
    expect(copy.value!.at, today);
    expect(await offline.correct('bank', 5), isTrue);
    await pumpEventQueue();

    // A connection lost later keeps the time of the last load.
    repository.loadError = const OfflineFailure();
    await offline.reload();
    expect((offline.state.stale, offline.state.fromCopy), (true, false));
    await offline.setAccount('other');
    await pumpEventQueue();
    expect(offline.state.accounts, isNull);
    await offline.setAccount(null);
    expect(copy.value, isNull);
  });
}
