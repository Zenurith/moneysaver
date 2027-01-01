import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/data/device_saved_copy.dart';
import 'package:pratical/data/device_waiting_transaction_repository.dart';
import 'package:pratical/features/auth/model/account.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/waiting_transaction.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

void main() {
  const storage = FlutterSecureStorage();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('a copy is only for the user it was kept for, until cleared', () async {
    final copy = savedAccountCopy(storage);
    await copy.write(
      'a',
      const Account(id: 'a', name: 'Aina', email: 'a@b.co', currency: 'USD'),
    );
    final again = savedAccountCopy(storage);
    expect(await again.read('b'), isNull);
    final account = (await again.read('a'))!;
    expect(
      [account.id, account.name, account.email, account.currency],
      ['a', 'Aina', 'a@b.co', 'USD'],
    );
    // Even when one is still being written.
    final late = copy.write('a', account);
    await copy.clear();
    await late;
    expect(await copy.read('a'), isNull);
  });

  test('a copy that cannot be read counts as none', () async {
    FlutterSecureStorage.setMockInitialValues({
      'copy_categories': '{"owner":"a","value":[{"id":1}]}',
    });
    expect(await savedCategoriesCopy(storage).read('a'), isNull);
  });

  test('every part of the form comes back as it was', () async {
    await savedCategoriesCopy(storage).write('a', const [
      Category(
        id: 'c',
        name: 'Kopi "O"',
        type: EntryType.income,
        icon: 'food',
        color: '#112233',
      ),
    ]);
    final category = (await savedCategoriesCopy(storage).read('a'))!.single;
    expect(
      [category.id, category.name, category.type, category.icon],
      ['c', 'Kopi "O"', EntryType.income, 'food'],
    );
    expect(category.color, '#112233');

    final at = DateTime(2026, 12, 24, 15, 30);
    await savedMoneyAccountsCopy(storage).write(
      'a',
      Loaded(const [
        MoneyAccount(
          id: 'm',
          name: 'TNG',
          kind: MoneyAccountKind.ewallet,
          opening: 1,
          balance: -2,
        ),
      ], at),
    );
    final accounts = (await savedMoneyAccountsCopy(storage).read('a'))!;
    expect(accounts.at, at);
    final account = accounts.value.single;
    expect(
      [account.id, account.name, account.kind],
      ['m', 'TNG', MoneyAccountKind.ewallet],
    );
    expect([account.opening, account.balance], [1, -2]);

    await savedRecentTransactionsCopy(storage).write('a', [
      Transaction(
        id: 't',
        type: EntryType.expense,
        categoryId: 'c',
        amount: 1550,
        date: DateTime(2026, 12, 24),
        note: 'Lunch',
        moneyAccountId: 'm',
      ),
    ]);
    final item = (await savedRecentTransactionsCopy(storage).read('a'))!.single;
    expect(
      [item.id, item.type, item.categoryId, item.amount, item.date],
      ['t', EntryType.expense, 'c', 1550, DateTime(2026, 12, 24)],
    );
    expect([item.note, item.moneyAccountId], ['Lunch', 'm']);
  });

  test('a month comes back with its totals and the time', () async {
    final at = DateTime(2026, 12, 24, 15, 30);
    final summary = MonthSummary(
      totals: const [
        CategoryTotal(type: EntryType.income, categoryId: 'pay', amount: 900),
        CategoryTotal(type: EntryType.expense, categoryId: 'c', amount: 250),
      ],
      recent: [
        Transaction(
          id: 't',
          type: EntryType.expense,
          categoryId: 'c',
          amount: 250,
          date: DateTime(2026, 12, 24),
          note: 'Lunch',
        ),
      ],
    );
    await savedOverviewCopy(storage)
        .write('a', Loaded((month: DateTime(2026, 12), summary: summary), at));
    expect(await savedOverviewCopy(storage).read('b'), isNull);
    final copy = (await savedOverviewCopy(storage).read('a'))!;
    expect((copy.at, copy.value.month), (at, DateTime(2026, 12)));
    final read = copy.value.summary;
    expect((read.income, read.spending, read.left), (900, 250, 650));
    expect(read.spendingByCategory.single.categoryId, 'c');
    expect((read.recent.single.id, read.recent.single.note), ('t', 'Lunch'));
  });

  test('the transactions and budgets of a month come back', () async {
    final at = DateTime(2026, 12, 24, 15, 30), month = DateTime(2026, 12);
    final item = Transaction(
      id: 't',
      type: EntryType.expense,
      categoryId: 'c',
      amount: 250,
      date: DateTime(2026, 12, 24),
    );
    await savedTransactionsCopy(storage)
        .write('a', Loaded((month: month, items: [item], hasMore: true), at));
    final list = (await savedTransactionsCopy(storage).read('a'))!;
    expect((list.at, list.value.month, list.value.hasMore), (at, month, true));
    expect(list.value.items.single.id, 't');

    await savedBudgetsCopy(storage).write(
      'a',
      Loaded((
        month: month,
        budgets: const [
          BudgetProgress(
            Budget(id: 'all', categoryId: null, limit: 900, alertThreshold: 80),
            750,
          ),
          BudgetProgress(
            Budget(id: 'b', categoryId: 'c', limit: 100, alertThreshold: 50),
            250,
          ),
        ],
      ), at),
    );
    final budgets = (await savedBudgetsCopy(storage).read('a'))!;
    expect((budgets.at, budgets.value.month), (at, month));
    final [all, one] = budgets.value.budgets;
    expect(
      (all.budget.id, all.budget.categoryId, all.spent),
      ('all', null, 750),
    );
    expect(
      (one.budget.categoryId, one.budget.limit, one.spent),
      ('c', 100, 250),
    );
    expect(
      (all.status, one.status),
      (BudgetStatus.nearLimit, BudgetStatus.over),
    );
  });

  test('bills, goals, debts and wishes come back whole', () async {
    final at = DateTime(2026, 12, 24, 15, 30), day = DateTime(2026, 12, 20);
    final instant = DateTime.utc(2026, 12, 20, 1, 2, 3, 4, 5);

    await savedBillsCopy(storage).write(
      'a',
      Loaded([
        Bill(
          id: 'b',
          name: 'Rent',
          categoryId: 'c',
          amount: 5,
          repeat: BillRepeat.monthly,
          dueDate: day,
          addedAt: instant,
        ),
        const Bill(
          id: 'e',
          name: 'Ended',
          categoryId: 'c',
          amount: 6,
          repeat: BillRepeat.weekly,
          dueDate: null,
        ),
      ], at),
    );
    final bills = (await savedBillsCopy(storage).read('a'))!;
    expect(bills.at, at);
    final [rent, ended] = bills.value;
    expect(
      [rent.id, rent.name, rent.categoryId, rent.amount, rent.repeat],
      ['b', 'Rent', 'c', 5, BillRepeat.monthly],
    );
    expect([rent.dueDate, rent.addedAt], [day, instant]);
    expect([ended.ended, ended.addedAt], [true, null]);

    await savedGoalsCopy(storage).write(
      'a',
      Loaded([
        SavingsGoal(
          id: 'g',
          name: 'Trip',
          target: 9,
          saved: 4,
          targetDate: day,
          wishId: 'w',
        ),
        const SavingsGoal(id: 'h', name: 'Any', target: 1),
      ], at),
    );
    final [trip, any] = (await savedGoalsCopy(storage).read('a'))!.value;
    expect(
      [trip.id, trip.name, trip.target, trip.saved, trip.targetDate],
      ['g', 'Trip', 9, 4, day],
    );
    expect([trip.wishId, any.wishId, any.targetDate], ['w', null, null]);

    await savedDebtsCopy(storage).write(
      'a',
      Loaded([
        Debt(
          id: 'd',
          name: 'Car',
          kind: DebtKind.loan,
          owed: 1,
          interest: 2,
          enteredOwed: 3,
          enteredAt: instant,
          enteredOn: day,
          startedOwed: 4,
          paid: 5,
          rate: 6,
          monthlyPayment: 7,
          billId: 'b',
        ),
      ], at),
    );
    final debt = (await savedDebtsCopy(storage).read('a'))!.value.single;
    expect([debt.id, debt.name, debt.kind], ['d', 'Car', DebtKind.loan]);
    expect([debt.owed, debt.interest, debt.enteredOwed], [1, 2, 3]);
    expect([debt.enteredAt, debt.enteredOn], [instant, day]);
    expect([debt.startedOwed, debt.paid, debt.rate], [4, 5, 6]);
    expect([debt.monthlyPayment, debt.billId], [7, 'b']);

    await savedWishesCopy(storage).write(
      'a',
      Loaded([
        Wish(
          id: 'w',
          name: 'Bag',
          reason: 'Old one broke',
          price: 9,
          kind: WishKind.need,
          addedOn: day,
          waitDays: 3,
          status: WishStatus.bought,
          mood: WishMood.calm,
          boughtOn: day,
          paid: 8,
          worth: WishWorth.unsure,
        ),
        Wish(
          id: 'x',
          name: 'Hat',
          price: 2,
          kind: WishKind.want,
          addedOn: day,
          waitDays: 30,
        ),
      ], at),
    );
    final [bag, hat] = (await savedWishesCopy(storage).read('a'))!.value;
    expect([bag.id, bag.name, bag.reason], ['w', 'Bag', 'Old one broke']);
    expect([bag.price, bag.kind, bag.addedOn], [9, WishKind.need, day]);
    expect([bag.waitDays, bag.status], [3, WishStatus.bought]);
    expect([bag.mood, bag.worth], [WishMood.calm, WishWorth.unsure]);
    expect([bag.boughtOn, bag.paid], [day, 8]);
    expect([hat.mood, hat.boughtOn, hat.paid, hat.worth], everyElement(isNull));
  });

  test('accounts kept without a time count as none', () async {
    FlutterSecureStorage.setMockInitialValues({
      'copy_money_accounts': '{"owner":"a","value":[]}',
    });
    expect(await savedMoneyAccountsCopy(storage).read('a'), isNull);
  });

  test('waiting transactions are kept per user', () async {
    const repository = DeviceWaitingTransactionRepository(storage);
    expect(await repository.load('a'), isEmpty);
    final draft = TransactionDraft(
      type: EntryType.income,
      categoryId: 'c',
      amount: 900,
      date: DateTime(2026, 12, 31),
    );
    await repository.save('a', [
      WaitingTransaction('1', draft, problem: 'No category'),
      WaitingTransaction('2', draft, deleted: true),
    ]);
    expect(await repository.load('b'), isEmpty);
    final [first, second] = await repository.load('a');
    expect(
      [first.id, first.problem, first.deleted],
      ['1', 'No category', false],
    );
    expect([second.id, second.problem, second.deleted], ['2', null, true]);
    expect(first.draft.amount, 900);
    expect(first.draft.date, DateTime(2026, 12, 31));
    expect(first.draft.moneyAccountId, isNull);
    await repository.save('a', const []);
    expect(await storage.readAll(), isEmpty);
  });
}
