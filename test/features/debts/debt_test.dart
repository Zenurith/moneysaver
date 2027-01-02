import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/debts/model/debt.dart';

void main() {
  Debt debt(
    String id,
    int owed, {
    int rate = 0,
    int? payment = 100,
    DebtKind kind = DebtKind.card,
    int? started,
  }) => Debt(
    id: id,
    name: id,
    kind: kind,
    owed: owed,
    enteredOwed: owed,
    enteredAt: DateTime(2026, 12, 24),
    enteredOn: DateTime(2026, 12, 24),
    startedOwed: started ?? owed,
    rate: rate,
    monthlyPayment: payment,
  );

  test('without interest it is a simple division, rounded up', () {
    final plan = DebtPlan([debt('a', 1001)]);
    expect(plan.months, 11);
    expect(plan.interest, 0);
  });

  test('adds a twelfth of the yearly interest each month', () {
    // 12% a year is 1% a month: 1000.00 + 10.00 - 505.00, then 505.00 + 5.05.
    final plan = DebtPlan([debt('a', 100000, rate: 1200, payment: 50500)]);
    expect(plan.interest, 1000 + 505 + 0 + 5);
    expect(plan.months, 3);
  });

  test('the payment of a finished debt stays with the user', () {
    final plan = DebtPlan([debt('a', 100), debt('b', 500)]);
    expect(plan.endsAfter, {'a': 1, 'b': 5});
  });

  test('only the extra moves to the next debt', () {
    final plan = DebtPlan([debt('a', 200), debt('b', 500)], extra: 100);
    // a ends in the first month with all of the extra. Then b gets 200 a month.
    expect(plan.endsAfter, {'a': 1, 'b': 3});
  });

  test('what is left of the extra in the last month is not lost', () {
    final plan = DebtPlan([debt('a', 150), debt('b', 150)], extra: 100);
    expect(plan.months, 1);
  });

  group('moving finished payments', () {
    test('starts the month after a debt ends', () {
      // a needs only half of its payment in the first month. The rest of that
      // month is not used, and then b gets 200 a month.
      final plan = DebtPlan([
        debt('a', 50),
        debt('b', 550),
      ], moveFinished: true);
      expect(plan.endsAfter, {'a': 1, 'b': 4});
    });

    test('adds up debt after debt, together with the extra', () {
      final plan = DebtPlan(
        [debt('a', 200), debt('b', 500), debt('c', 900)],
        extra: 100,
        moveFinished: true,
      );
      expect(plan.endsAfter, {'a': 1, 'b': 3, 'c': 4});
    });

    test('goes to the chosen debt first', () {
      final debts = [debt('a', 100), debt('b', 500), debt('c', 500, rate: 1)];
      final plan = DebtPlan(debts, moveFinished: true, first: 'b');
      expect(plan.endsAfter['b'], 3);
      expect(DebtPlan(debts, moveFinished: true).endsAfter['c'], 3);
    });

    test('can end a debt that never would', () {
      final debts = [
        debt('a', 120000, rate: 1000, payment: 1000),
        debt('b', 200),
      ];
      expect(DebtPlan(debts).months, isNull);
      expect(DebtPlan(debts, moveFinished: true).months, isNotNull);
    });

    test('leaves out debts that are already paid off', () {
      final debts = [debt('gone', 0), debt('b', 500)];
      expect(DebtPlan(debts, moveFinished: true).months, 5);
    });
  });

  test('the extra goes to the highest interest unless one is chosen', () {
    final debts = [
      debt('phone', 50000, payment: 5000),
      debt('small', 40000, payment: 5000),
      debt('card', 200000, rate: 1800, payment: 5000),
      debt('friend', 100, payment: null, kind: DebtKind.person),
      debt('gone', 0),
    ];
    List<String> order([String? first]) => [
      for (final debt in DebtPlan.order(debts, first: first)) debt.id,
    ];
    expect(order(), ['card', 'small', 'phone']);
    expect(order('phone'), ['phone', 'card', 'small']);
    expect(order('gone'), order(), reason: 'it no longer needs the extra');
    final usual = DebtPlan(debts, extra: 20000);
    final chosen = DebtPlan(debts, extra: 20000, first: 'phone');
    expect(usual.interest, lessThan(chosen.interest));
    expect(chosen.endsAfter['phone'], lessThan(usual.endsAfter['phone']!));
    expect(usual.endsAfter.keys, isNot(contains('friend')));
  });

  test('a debt that never ends does not hide the others', () {
    final standing = debt('a', 120000, rate: 1000, payment: 1000);
    final plan = DebtPlan([standing, debt('b', 200)]);
    expect(plan.months, isNull);
    expect(plan.endless.single.id, 'a');
    expect(plan.endsAfter['b'], 2);
    expect(standing.neverEnds, isTrue);
    expect(DebtPlan([standing], extra: 1000).months, isNotNull);
    final growing = debt('a', 100000000000, rate: 10000, payment: 1);
    expect(DebtPlan([growing]).months, isNull);
  });

  test('the needed payment is just enough', () {
    for (final (owed, rate) in [(120000, 1000), (100000000000, 10000)]) {
      final needed = DebtPlan.neededPayment(debt('a', owed, rate: rate));
      DebtPlan paying(int payment) =>
          DebtPlan([debt('a', owed, rate: rate, payment: payment)]);
      expect(needed % 100, 0);
      expect(paying(needed).months, isNotNull);
      expect(paying(needed - 100).months, isNull);
    }
  });

  test('tells never from very slowly', () {
    final slow = debt('a', 100000, payment: 1);
    expect(DebtPlan([slow]).months, isNull);
    expect(slow.neverEnds, isFalse);
  });

  test('nothing owed is finished already', () {
    expect(DebtPlan([debt('a', 0)]).months, 0);
  });

  test('checks what is entered', () {
    expect(DebtInputRules.rateOf('4.5'), 450);
    expect(DebtInputRules.rateOf('100.01'), isNull);
    expect(DebtInputRules.rate('0'), isNull);
    expect(DebtInputRules.loanRate('0'), contains('Already included'));
    expect(DebtInputRules.loanRate('3'), isNull);
    expect(DebtInputRules.countOf(' 3 '), 3);
    expect(DebtInputRules.countOf('0'), isNull);
    expect(DebtInputRules.countOf('361'), isNull);
    expect(DebtInputRules.optionalPayment(' '), isNull);
    expect(DebtInputRules.optionalPayment('0'), isNotNull);
    expect(DebtInputRules.extra(' '), isNull);
    expect(DebtInputRules.extra('x'), isNotNull);
  });

  DebtPayment paid(String id, int day, {int recorded = 25, String? bill}) =>
      DebtPayment(
        id: id,
        categoryId: 'bills',
        amount: 1,
        paidOn: DateTime(2026, 12, day),
        recordedAt: DateTime(2026, 12, recorded),
        fromBill: bill != null,
        billId: bill,
      );

  test('counts payments from the day the balance was entered', () {
    final car = debt('car', 100);
    expect(car.counts(paid('same day', 24)), isTrue);
    expect(car.counts(paid('day before', 23)), isFalse);
    expect(car.isEarlier(paid('day before', 23)), isFalse);
    // Recorded before the balance was entered, even if dated the same day.
    expect(car.counts(paid('older', 24, recorded: 24)), isFalse);
    expect(car.isEarlier(paid('older', 24, recorded: 24)), isTrue);
    expect(DebtInputRules.extraPaidOn(car, DateTime(2026, 12, 24)), isNull);
    expect(
      DebtInputRules.extraPaidOn(car, DateTime(2026, 12, 23)),
      contains('Thu, 24 Dec 2026'),
    );
  });

  test('undoes any extra payment, but only the latest of each bill', () {
    final all = [
      paid('extra', 24),
      paid('b2', 24, bill: 'b'),
      paid('b1', 24, bill: 'b'),
      paid('old bill', 24, bill: 'a'),
      paid('older extra', 24),
    ];
    expect(
      [
        for (final payment in all)
          if (payment.canUndo(all)) payment.id,
      ],
      ['extra', 'b2', 'old bill', 'older extra'],
    );
  });

  test('only money owed to a person may have no payment', () {
    String? check(DebtKind kind) => DebtInputRules.draft(
      DebtDraft(name: 'a', kind: kind, owed: 1, rate: 0, monthlyPayment: null),
    );
    expect(check(DebtKind.person), isNull);
    expect(check(DebtKind.card), isNotNull);
  });

  test('progress is how much lower the debt is than at the start', () {
    final started = debt('a', 750, started: 1000);
    expect((started.cleared, started.progress), (250, .25));
    expect(debt('a', 1000).progress, 0);
    final grown = debt('a', 1300, started: 1000);
    expect((grown.cleared, grown.progress), (-300, null));
    expect(debt('a', 0, started: 0).progress, isNull);
  });

  test('a month of interest is rounded to the nearest sen', () {
    // 4% a year on 1.50 is exactly half a sen a month.
    expect(monthlyInterest(150, 400), 1);
    expect(monthlyInterest(149, 400), 0);
    expect(monthlyInterest(449, 400), 1);
  });
}
