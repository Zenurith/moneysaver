import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/waiting_transaction.dart';
import 'package:pratical/features/transactions/presenter/transaction_presenter.dart';
import 'package:pratical/features/transactions/presenter/waiting_transaction_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository server;
  late FakeWaitingTransactionRepository device;
  late WaitingTransactionPresenter waiting;
  late TransactionPresenter transactions;
  late List<PresentationEffect> effects;
  setUp(() async {
    server = FakeTransactionRepository();
    device = FakeWaitingTransactionRepository();
    waiting = WaitingTransactionPresenter(device, server);
    transactions = TransactionPresenter(
      server,
      now: () => DateTime(2026, 12, 24),
      keeper: waiting,
    );
    effects = [];
    waiting.effects.listen(effects.add);
    transactions.effects.listen(effects.add);
    await waiting.setAccount('a');
    await transactions.setAccount('a');
  });
  tearDown(() {
    waiting.dispose();
    transactions.dispose();
  });

  TransactionDraft draft({
    int amount = 1550,
    String categoryId = 'food',
    EntryType type = EntryType.expense,
  }) => TransactionDraft(
    type: type,
    categoryId: categoryId,
    amount: amount,
    date: DateTime(2026, 12, 24),
  );
  List<int> amounts() => [
    for (final item in waiting.state.items) item.draft.amount,
  ];

  test('online, nothing is kept on the device', () async {
    expect(await transactions.save(draft()), isTrue);
    expect(server.stored, hasLength(1));
    expect(device.stored, isEmpty);
    expect(effects.single, isA<DataChanged>());
  });

  test('offline, it counts as saved and is sent once later', () async {
    server.changeError = const OfflineFailure();
    expect(await transactions.save(draft()), isTrue);
    expect(transactions.state.error, isNull);
    expect(waiting.offline, isTrue);
    expect(device.stored['a'], hasLength(1));
    expect(effects, isEmpty, reason: 'the server has nothing new');

    server.changeError = null;
    await waiting.send();
    expect(server.stored.values.single.amount, 1550);
    expect(waiting.state.items, isEmpty);
    expect(waiting.offline, isFalse);
    expect(device.stored, isEmpty);
    expect(effects.single, isA<DataChanged>());
  });

  test('a lost reply never adds it twice', () async {
    server
      ..loseReply = true
      ..changeError = const OfflineFailure();
    await transactions.save(draft());
    server
      ..loseReply = false
      ..changeError = null;
    await waiting.send();
    expect(server.stored, hasLength(1));
  });

  testWidgets('a slow connection is given up after a few seconds', (
    tester,
  ) async {
    // Made here, so they follow the clock of this test.
    final waiting = WaitingTransactionPresenter(device, server);
    final transactions = TransactionPresenter(server, keeper: waiting);
    addTearDown(waiting.dispose);
    addTearDown(transactions.dispose);
    await waiting.setAccount('a');
    await transactions.setAccount('a');
    server.changeGate = Completer();
    bool? saved;
    unawaited(transactions.save(draft()).then((value) => saved = value));
    await tester.pump(const Duration(seconds: 5));
    expect(saved, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(saved, isTrue);
    expect(waiting.state.items, hasLength(1));
    // The first attempt arrives after all.
    server.changeGate!.complete();
    server.changeGate = null;
    await waiting.send();
    expect(server.stored, hasLength(1));
  });

  test('what the server refuses is shown in the form', () async {
    server.changeError = const AppFailure('No such category');
    expect(await transactions.save(draft()), isFalse);
    expect(transactions.state.error, 'No such category');
    expect(waiting.state.items, isEmpty);
  });

  test('once offline, the next one is kept without waiting', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft(amount: 1));
    server.changeGate = Completer();
    expect(await transactions.save(draft(amount: 2)), isTrue);
    expect(amounts(), [1, 2]);
    server.changeError = null;
    server.changeGate!.complete();
    server.changeGate = null;
    await pumpEventQueue();
    expect(server.stored, hasLength(2), reason: 'keeping it also tries again');
  });

  test('changes and deletes one that is still waiting', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft(amount: 1));
    await transactions.save(draft(amount: 2));
    final [first, second] = waiting.state.items;
    expect(await transactions.save(draft(amount: 3), id: first.id), isTrue);
    expect(await transactions.delete(second.id), isTrue);
    expect(amounts(), [3]);
    expect(waiting.keeps(second.id), isFalse);

    await pumpEventQueue();
    server.changeError = null;
    server.changes.clear();
    await waiting.send();
    expect(server.stored.values.single.amount, 3);
    // In case it had arrived and only the reply was lost.
    expect(server.changes, ['add', 'delete ${second.id}']);
    expect(device.stored, isEmpty);
  });

  test('one that is refused stays, and the others are sent', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft(amount: 1, categoryId: 'gone'));
    await transactions.save(draft(amount: 2));
    await pumpEventQueue();
    final refusing = _Refusing();
    final later = WaitingTransactionPresenter(device, refusing);
    addTearDown(later.dispose);
    await later.setAccount('a');
    expect(refusing.stored.values.single.amount, 2);
    expect(later.state.items.single.problem, 'No such category');
    expect(later.state.worthRetrying, isFalse);
    expect(device.stored['a']!.single.problem, 'No such category');

    await later.keep(later.state.items.single.id, draft(amount: 1));
    await pumpEventQueue();
    expect(refusing.stored, hasLength(2));
    expect(later.state.items, isEmpty);
  });

  test('a change made while it is being sent is sent too', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft(amount: 1));
    final id = waiting.state.items.single.id;
    server
      ..changeError = null
      ..changeGate = Completer();
    final sending = waiting.send();
    await pumpEventQueue();
    expect(waiting.state.sending, isTrue);
    await waiting.keep(id, draft(amount: 5));
    server.changeGate!.complete();
    await sending;
    expect(server.stored[id]!.amount, 5);
    expect(waiting.state.items, isEmpty);
  });

  test('they outlast a session that ends, for the same user only', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft());
    await waiting.setAccount(null);
    expect(waiting.state.items, isEmpty);
    server.changeError = null;
    await waiting.setAccount('b');
    expect(server.stored, isEmpty);
    await waiting.setAccount('a');
    expect(server.stored, hasLength(1));
  });

  test('they are erased with an account the user leaves', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft());
    await waiting.setAccount(null);
    await waiting.forget('a');
    expect(device.stored, isEmpty);
  });

  test('one arriving after the user changed is not announced', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft());
    server
      ..changeError = null
      ..changeGate = Completer();
    final sending = waiting.send();
    await pumpEventQueue();
    await waiting.setAccount('b');
    server.changeGate!.complete();
    await sending;
    expect(effects, isEmpty);
    expect(waiting.state.sending, isFalse);
    // Sent again for the first user, which changes nothing.
    expect(device.stored['a'], hasLength(1));
  });

  test('a send that fails after the user changed says nothing', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft());
    server.changeGate = Completer();
    final sending = waiting.send();
    await pumpEventQueue();
    await waiting.setAccount('b');
    server.changeGate!.complete();
    await sending;
    expect(waiting.offline, isFalse);
  });

  test('a form that cannot be kept is not lost', () async {
    server.changeError = const OfflineFailure();
    device.error = StateError('full');
    expect(await transactions.save(draft()), isFalse);
    expect(transactions.state.error, contains('could not be kept'));
    expect(waiting.state.items, isEmpty);
  });

  test('what could not be read is never written over', () async {
    device.stored['b'] = [WaitingTransaction('1', draft(amount: 7))];
    device.error = StateError('locked');
    await waiting.setAccount('b');
    server.changeError = const OfflineFailure();
    device.error = null;
    await waiting.keep('2', draft(amount: 8), failed: true);
    expect([for (final item in device.stored['b']!) item.draft.amount], [7, 8]);
  });

  test('adds up what waits, apart from what was deleted', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft(amount: 100));
    await transactions.save(draft(amount: 250));
    await transactions.save(draft(amount: 40, type: EntryType.income));
    await transactions.delete(waiting.state.items.first.id);
    final totals = WaitingTransaction.totals(waiting.state.items);
    expect(totals, (spent: 250, received: 40));
  });

  test('one deleted just as it arrives is deleted on the server', () async {
    server.changeError = const OfflineFailure();
    await transactions.save(draft());
    final id = waiting.state.items.single.id;
    server
      ..changeError = null
      ..changeGate = Completer();
    final sending = waiting.send();
    await pumpEventQueue();
    // Arrived, but not yet taken off the list when the user deletes it.
    server.changeGate!.complete();
    server.changeGate = null;
    device.saveGate = Completer();
    await pumpEventQueue();
    expect(waiting.keeps(id), isTrue);
    final deleting = transactions.delete(id);
    device.saveGate!.complete();
    device.saveGate = null;
    expect(await deleting, isTrue);
    await sending;
    await waiting.send();
    await pumpEventQueue();
    expect(server.stored, isEmpty);
    expect(device.stored, isEmpty);
  });

  test('one that fails after the user changed is not kept for them', () async {
    server
      ..changeGate = Completer()
      ..changeError = const OfflineFailure();
    final saving = transactions.save(draft());
    await pumpEventQueue();
    await waiting.setAccount('b');
    await transactions.setAccount('b');
    server.changeGate!.complete();
    expect(await saving, isFalse);
    await pumpEventQueue();
    expect(waiting.state.all, isEmpty);
    expect(device.stored, isEmpty);
  });
}

/// Refuses a category that is gone, like the database.
class _Refusing extends FakeTransactionRepository {
  @override
  Future<void> add(String id, TransactionDraft draft) =>
      draft.categoryId == 'gone'
      ? throw const AppFailure('No such category')
      : super.add(id, draft);
}
