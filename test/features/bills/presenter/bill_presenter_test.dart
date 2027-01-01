import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/bills/presenter/bill_presenter.dart';

import '../../../support/fake_device.dart';
import '../../../support/fake_bill_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  final today = DateTime(2026, 12, 24);
  final due = DateTime(2026, 12, 28);
  late FakeTransactionRepository transactions;
  late FakeBillRepository repository;
  late BillPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    transactions = FakeTransactionRepository();
    repository = FakeBillRepository(transactions)..put('rent');
    presenter = BillPresenter(repository, now: () => today);
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('a');
  });
  tearDown(() => presenter.dispose());

  Bill rent() => presenter.state.bills!.firstWhere((b) => b.id == 'rent');
  Future<bool> pay(Bill bill, {int amount = 5000}) =>
      presenter.pay(bill, amount: amount, paidOn: today);
  BillDraft draft({
    String name = 'Phone',
    int amount = 3000,
    BillRepeat repeat = BillRepeat.monthly,
    DateTime? date,
  }) => BillDraft(
    name: name,
    categoryId: 'bills',
    amount: amount,
    repeat: repeat,
    dueDate: date,
  );

  test('adds, edits and deletes without touching transactions', () async {
    expect(await presenter.save(draft(name: ' Phone ', date: due)), isTrue);
    await pumpEventQueue();
    final phone = presenter.state.bills!.last;
    expect(phone.name, 'Phone');
    await presenter.save(draft(amount: 1, date: due), bill: phone);
    await presenter.delete('rent');
    await pumpEventQueue();
    expect(presenter.state.bills!.single.amount, 1);
    expect(effects, isEmpty);
  });

  test('editing sends the due date only when it changed', () async {
    await presenter.save(draft(date: due), bill: rent());
    expect(repository.draft!.dueDate, isNull);
    await presenter.save(draft(date: today), bill: rent());
    expect(repository.draft!.dueDate, today);
  });

  test('paying adds a transaction and undoing removes it', () async {
    await presenter.openBill('rent');
    expect(await pay(rent(), amount: 5500), isTrue);
    await pumpEventQueue();
    expect(transactions.stored.values.single.amount, 5500);
    expect(rent().dueDate, DateTime(2027, 1, 28));
    expect(effects.single, isA<DataChanged>());

    await presenter.undoPayment(presenter.state.payments!.single.id);
    await pumpEventQueue();
    expect(transactions.stored, isEmpty);
    expect(rent().dueDate, due);
    expect(effects, hasLength(2));
  });

  test('retrying after a lost reply pays once', () async {
    final bill = rent();
    presenter.beginEditing();
    repository
      ..changeError = const AppFailure('offline')
      ..loseReply = true;
    expect(await pay(bill), isFalse);
    repository
      ..changeError = null
      ..loseReply = false;
    expect(await pay(bill, amount: 6000), isTrue);
    expect(transactions.stored.values.single.amount, 6000);
    expect(repository.bills['rent']!.dueDate, DateTime(2027, 1, 28));
  });

  test('a bill paid elsewhere is refused', () async {
    final seen = rent();
    repository.put('rent', due: DateTime(2027, 1, 28));
    expect(await pay(seen), isFalse);
    expect(presenter.state.error, contains('already paid'));
    expect(transactions.stored, isEmpty);
  });

  test('invalid input never reaches the repository', () async {
    await presenter.save(draft(name: ' ', date: due));
    await presenter.save(draft(amount: 0, date: due));
    await presenter.save(draft());
    expect(presenter.state.error, 'Choose a due date');
    await pay(rent(), amount: 0);
    await presenter.pay(rent(), amount: 1, paidOn: DateTime(2026, 12, 25));
    expect(repository.changes, isEmpty);
    expect(presenter.state.error, contains('today'));
  });

  test('a paid bill needs a date only to start repeating', () async {
    repository.put('once', repeat: BillRepeat.none);
    await presenter.reload();
    Bill once() => presenter.state.bills!.firstWhere((b) => b.id == 'once');
    await pay(once());
    await pumpEventQueue();
    expect(once().dueDate, isNull);
    expect(await presenter.save(draft(), bill: once()), isFalse);
    expect(
      await presenter.save(draft(repeat: BillRepeat.none), bill: once()),
      isTrue,
    );
  });

  test('a second change is ignored while saving', () async {
    repository.changeGate = Completer();
    final first = pay(rent());
    expect(await pay(rent()), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, ['pay rent']);
  });

  test("another bill's slow payments are ignored", () async {
    await pay(rent());
    repository.put('phone');
    final slow = repository.loadGate = Completer();
    final first = presenter.openBill('rent');
    repository.loadGate = null;
    await presenter.openBill('phone');
    slow.complete();
    await first;
    expect(presenter.state.payments, isEmpty);
  });

  test('a failed refresh keeps the bills', () async {
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.bills, hasLength(1));
    expect(presenter.state.loadError, 'offline');
  });

  test("one user's bills never reach the next user", () async {
    final slow = repository.loadGate = repository.changeGate = Completer();
    final reload = presenter.reload();
    final paying = pay(rent());
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(await paying, isFalse);
    expect(presenter.state.bills, isNull);
    expect(effects, isEmpty);
  });

  test('a copy can be seen, but not changed, until they load', () async {
    final at = DateTime(2026, 12, 20, 9, 5), now = DateTime(2026, 12, 24);
    final copy = FakeSavedCopy<Loaded<List<Bill>>>();
    void keep() => copy
      ..owner = 'a'
      ..value = Loaded([
        Bill(
          id: 'old',
          name: 'Old',
          categoryId: 'bills',
          amount: 1,
          repeat: BillRepeat.monthly,
          dueDate: due,
        ),
      ], at);
    keep();
    final offline = BillPresenter(repository, now: () => now, copy: copy);
    addTearDown(offline.dispose);
    repository.loadError = const OfflineFailure();
    await offline.setAccount('a');
    await pumpEventQueue();
    expect(offline.state.bills!.single.id, 'old');
    expect((offline.state.stale, offline.state.updatedAt), (true, at));
    expect(await offline.delete('old'), isFalse);
    expect(offline.state.error, viewOnlyMessage);
    expect(repository.changes, isEmpty);
    await offline.openBill('old');
    expect((offline.state.fromCopy, offline.state.updatedAt), (true, at));

    repository.loadError = null;
    await offline.reload();
    expect(offline.state.bills!.single.id, isNot('old'));
    expect((offline.state.stale, offline.state.updatedAt), (false, now));
    expect(copy.value!.value.single.id, offline.state.bills!.single.id);
    expect(copy.value!.at, now);

    repository.loadError = const OfflineFailure();
    await offline.setAccount('other');
    await pumpEventQueue();
    expect(offline.state.bills, isNull);
    await offline.setAccount(null);
    expect(copy.value, isNull);

    // A copy that is read late does not replace what loaded.
    keep();
    repository.loadError = null;
    final slow = copy.gate = Completer();
    await offline.setAccount('a');
    slow.complete();
    await pumpEventQueue();
    expect(offline.state.fromCopy, isFalse);
    expect(offline.state.bills!.single.id, isNot('old'));
  });
}
