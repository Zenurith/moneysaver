import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/debts/presenter/debt_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_bill_repository.dart';
import '../../../support/fake_debt_repository.dart';
import '../../../support/fake_report_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeBillRepository bills;
  late FakeDebtRepository repository;
  late FakeReportRepository reports;
  late DebtPresenter presenter;
  setUp(() {
    transactions = FakeTransactionRepository();
    bills = FakeBillRepository(transactions);
    repository = FakeDebtRepository(bills);
    reports = FakeReportRepository(transactions);
    presenter = DebtPresenter(
      repository,
      reports,
      now: () => DateTime(2026, 12, 31),
    );
  });
  tearDown(() => presenter.dispose());

  DebtDraft draft({
    String name = ' Car ',
    DebtKind kind = DebtKind.instalments,
    int owed = 100000,
    int rate = 0,
    int? payment = 10000,
    String? billId,
  }) => DebtDraft(
    name: name,
    kind: kind,
    owed: owed,
    rate: rate,
    monthlyPayment: payment,
    billId: billId,
  );

  test('plans with and without the extra', () async {
    repository
      ..put('Car')
      ..put('Friend', owed: 500, payment: null, kind: DebtKind.person)
      ..put('Done', owed: 0);
    await presenter.setAccount('a');
    expect(presenter.state.totalOwed, 100500);
    expect(presenter.state.paidOff.single.id, 'Done');
    expect(presenter.state.hasUnplanned, isTrue);
    expect(presenter.state.plan.months, 10);
    expect(presenter.monthAfter(2), DateTime(2027, 2));
    presenter.setExtra(10000);
    expect(presenter.state.fasterPlan.months, 5);
    expect(presenter.state.plan.months, 10);
    presenter.setExtra(-1);
    expect(presenter.state.extra, 10000);
  });

  test('moves finished payments only when there is another debt', () async {
    repository.put('Car');
    await presenter.setAccount('a');
    presenter.setMoveFinished(true);
    expect(presenter.state.faster, isFalse);
    expect(presenter.state.fasterPlan, same(presenter.state.plan));

    // The Phone ends after 1 month, and its payment then goes to the Car.
    repository.put('Phone', owed: 100);
    await presenter.reload();
    expect(presenter.state.faster, isTrue);
    expect(presenter.state.plan.months, 10);
    expect(presenter.state.fasterPlan.months, 6);
    await presenter.openDebt('Car');
    expect(presenter.state.moveFinished, isTrue);
  });

  test('the extra and its debt are forgotten when opened again', () async {
    repository
      ..put('Car')
      ..put('Phone');
    await presenter.setAccount('a');
    presenter
      ..setExtra(5)
      ..setMoveFinished(true)
      ..setFirst('Phone');
    expect(presenter.state.planned.first.id, 'Phone');
    await presenter.openPlanner();
    expect(presenter.state.extra, 0);
    expect(presenter.state.moveFinished, isFalse);
    expect(presenter.state.firstId, isNull);
  });

  test('works out what a usual month leaves', () async {
    await presenter.setAccount('a');
    expect(reports.loads, isEmpty, reason: 'only the planner needs it');
    await presenter.openPlanner();
    expect(presenter.state.usual, isA<UsualMonthUnknown>());

    transactions
      ..put(testTransaction('spent', amount: 300, date: DateTime(2026, 11, 2)))
      ..put(
        testTransaction(
          'pay',
          type: EntryType.income,
          amount: 1000,
          date: DateTime(2026, 11, 1),
        ),
      )
      // This month is not finished.
      ..put(testTransaction('now', amount: 900, date: DateTime(2026, 12, 2)));
    await presenter.openPlanner();
    expect((presenter.state.usual as UsualMonthLeaves).amount, 700);

    reports.error = const AppFailure('offline');
    await presenter.openPlanner();
    expect(presenter.state.usual, isA<UsualMonthFailed>());
    expect(presenter.state.loadError, isNull, reason: 'the plan still works');
  });

  test('checks what is entered before saving', () async {
    await presenter.setAccount('a');
    expect(await presenter.save(draft(name: ' ')), isFalse);
    expect(await presenter.save(draft(owed: -1)), isFalse);
    expect(await presenter.save(draft(payment: 0)), isFalse);
    expect(await presenter.save(draft(payment: null)), isFalse);
    expect(presenter.state.error, isNotNull);
    expect(repository.changes, isEmpty);
  });

  test('only loans and cards keep a rate', () async {
    await presenter.setAccount('a');
    await presenter.save(draft(kind: DebtKind.person, rate: 500));
    expect(repository.debts.values.single.rate, 0);
  });

  test('a retry after a lost reply keeps one debt', () async {
    await presenter.setAccount('a');
    presenter.beginEditing();
    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await presenter.save(draft()), isFalse);
    expect(presenter.state.error, 'offline');
    repository.changeError = null;
    expect(await presenter.save(draft()), isTrue);
    expect(repository.debts.values.single.name, 'Car');
  });

  test('an edit leaves the balance and payments alone', () async {
    repository
      ..put('Car')
      ..put('Card', rate: 1800);
    repository.interest['Card'] = 1500;
    await presenter.setAccount('a');
    final [car, card] = presenter.state.debts!;
    expect((card.owed, presenter.state.estimated), (101500, true));
    await presenter.save(draft(owed: 5, billId: 'b'), debt: car);
    await presenter.save(draft(kind: DebtKind.card, rate: 900), debt: card);
    expect(repository.changes, ['update', 'update']);
    expect(repository.debts['Car']!.owed, 100000);
    await presenter.updateBalance(car, 5);
    expect(await presenter.updateBalance(car, -1), isFalse);
    expect(repository.debts['Car']!.owed, 5);
    await presenter.reload();
    expect(presenter.state.debts!.first.enteredOn, DateTime(2026, 12, 31));
  });

  test('adds a debt with its bill once, and deletes both', () async {
    await presenter.setAccount('a');
    final effects = <PresentationEffect>[];
    final listening = presenter.effects.listen(effects.add);
    NewDebtBill bill({String category = 'bills'}) =>
        NewDebtBill(categoryId: category, dueDate: DateTime(2027, 1, 31));
    final person = draft(kind: DebtKind.person, payment: null);
    expect(await presenter.save(person, newBill: bill()), isFalse);
    expect(presenter.state.error, 'Enter a monthly payment');
    expect(await presenter.save(draft(), newBill: bill(category: '')), isFalse);
    expect(repository.changes, isEmpty);

    presenter.beginEditing();
    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await presenter.save(draft(), newBill: bill()), isFalse);
    repository.changeError = null;
    expect(await presenter.save(draft(), newBill: bill()), isTrue);
    await presenter.reload();
    final debt = presenter.state.debts!.single;
    final added = bills.bills.values.single;
    expect((added.name, added.amount), ('Car', 10000));
    expect((debt.billId, debt.monthlyPayment), (added.id, 10000));

    expect(await presenter.delete(debt.id, withBill: true), isTrue);
    expect(bills.bills, isEmpty);
    expect(effects, everyElement(isA<BillsChanged>()));
    expect(effects, hasLength(2));
    await listening.cancel();
  });

  test('records an extra payment once and undoes it', () async {
    repository.put('Car');
    await presenter.setAccount('a');
    await presenter.openDebt('Car');
    final effects = <Object>[];
    final listening = presenter.effects.listen(effects.add);
    final car = presenter.state.openDebt!;
    Future<bool> pay({int amount = 300, int day = 25, String to = 'food'}) =>
        presenter.pay(
          car,
          amount: amount,
          paidOn: DateTime(2026, 12, day),
          categoryId: to,
          moneyAccountId: 'bank',
        );
    expect(await pay(amount: 0), isFalse);
    expect(await pay(to: ''), isFalse);
    expect(await pay(day: 32), isFalse, reason: 'in the future');
    expect(await pay(day: 23), isFalse, reason: 'before the balance');
    expect(presenter.state.error, contains('already part of it'));
    expect(repository.changes, isEmpty);

    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await pay(), isFalse);
    repository.changeError = null;
    expect(await pay(amount: 400), isTrue);
    await presenter.reload();
    final transaction = transactions.stored.values.single;
    expect((transaction.amount, transaction.note), (400, 'Car'));
    expect(transaction.moneyAccountId, 'bank');
    expect(presenter.state.openDebt!.owed, 99600);

    final payment = presenter.state.payments!.single;
    expect(payment.fromBill, isFalse);
    expect(await presenter.undoPayment(payment.id), isTrue);
    await presenter.reload();
    expect(presenter.state.openDebt!.owed, 100000);
    expect(transactions.stored, isEmpty);
    expect(effects, hasLength(2), reason: 'only when transactions changed');
    await listening.cancel();
  });

  test('payments through the bill lower the debt', () async {
    bills.put('loan');
    Future<void> pay(String id, int amount) => bills.pay(
      id,
      bills.bills['loan']!,
      amount: amount,
      paidOn: DateTime(2026, 12, 24),
    );
    await pay('before', 100);
    repository.put('Car', billId: 'loan');
    await presenter.setAccount('a');
    await presenter.openDebt('Car');
    expect(presenter.state.payments, isEmpty);
    await pay('after', 200);
    await presenter.reload();
    expect(presenter.state.payments!.single.amount, 200);
    expect(presenter.state.openDebt!.owed, 99800);
    await bills.undoPayment('after');
    await presenter.reload();
    expect(presenter.state.payments, isEmpty);
    expect(presenter.state.openDebt!.owed, 100000);
  });

  test('a failed load keeps the debts on show', () async {
    repository.put('Car');
    await presenter.setAccount('a');
    repository.loadError = const AppFailure('offline');
    await presenter.reload();
    expect(presenter.state.loadError, 'offline');
    expect(presenter.state.debts, hasLength(1));
  });

  test("one user's debts never reach the next user", () async {
    repository.put('Car');
    await presenter.setAccount('a');
    presenter.setExtra(5);
    final gate = repository.loadGate = reports.gate = Completer();
    final loading = presenter.refreshPlanner();
    final next = presenter.setAccount(null);
    gate.complete();
    await loading;
    await next;
    expect(presenter.state.debts, isNull);
    expect(presenter.state.extra, 0);
    expect(presenter.state.usual, isA<UsualMonthLoading>());
    final loads = repository.loads;
    await presenter.reload();
    expect(repository.loads, loads);
  });

  group('a debt that ends', () {
    late List<String> ended;
    setUp(() {
      ended = [];
      presenter.effects.listen((effect) {
        if (effect is DebtPaidOff) ended.add(effect.debtId);
      });
    });
    Future<bool> pay(String id, int amount) => presenter.pay(
      presenter.state.debts!.firstWhere((debt) => debt.id == id),
      amount: amount,
      paidOn: DateTime(2026, 12, 31),
      categoryId: 'bills',
    );

    test('is told once, for a payment or a new balance', () async {
      repository
        ..put('Car', owed: 1000)
        ..put('Friend', owed: 500, payment: null, kind: DebtKind.person)
        ..put('Card', owed: 700, rate: 1800)
        ..put('Done', owed: 0);
      await presenter.setAccount('a');
      await pay('Car', 400);
      await pumpEventQueue();
      expect(ended, isEmpty);
      await pay('Car', 600);
      await pumpEventQueue();
      expect(ended, ['Car']);
      await presenter.updateBalance(
        presenter.state.debts!.firstWhere((debt) => debt.id == 'Friend'),
        0,
      );
      await pumpEventQueue();
      expect(ended, ['Car', 'Friend']);
      await pay('Card', 700);
      await presenter.reload();
      expect(ended, ['Car', 'Friend'], reason: 'cards are used again');
    });

    test('is told after a failed load, but not without a payment', () async {
      repository
        ..put('Car', owed: 1000)
        ..put('Phone', owed: 1000);
      await presenter.setAccount('a');
      repository.loadError = const AppFailure('offline');
      await pay('Car', 1000);
      await pumpEventQueue();
      expect(ended, isEmpty);
      repository.loadError = null;
      await presenter.reload();
      expect(ended, ['Car']);

      // Paid on another device.
      repository.put('Phone', owed: 0);
      await presenter.reload();
      expect(presenter.state.unpaid, isEmpty);
      expect(ended, ['Car']);
    });

    test('is not told to the next account', () async {
      repository.put('Car', owed: 1000);
      await presenter.setAccount('a');
      repository.loadError = const AppFailure('offline');
      await pay('Car', 1000);
      await presenter.setAccount('b');
      repository.loadError = null;
      await presenter.reload();
      expect(ended, isEmpty);
    });
  });
}
