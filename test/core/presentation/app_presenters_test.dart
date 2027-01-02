import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/app_presenters.dart';
import 'package:pratical/features/advice/model/advice_repository.dart';
import 'package:pratical/features/advice/model/wish_chat.dart';
import 'package:pratical/features/affordability/model/affordability.dart';
import 'package:pratical/features/auth/model/account.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/main.dart';
import 'package:pratical/models/finance.dart';

import '../../support/fake_auth_repository.dart';
import '../../support/fake_bill_repository.dart';
import '../../support/fake_budget_repository.dart';
import '../../support/fake_category_repository.dart';
import '../../support/fake_debt_repository.dart';
import '../../support/fake_device.dart';
import '../../support/fake_file_opener.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_money_account_repository.dart';
import '../../support/fake_picture_reader.dart';
import '../../support/fake_reminder_repository.dart';
import '../../support/fake_savings_repository.dart';
import '../../support/fake_transaction_repository.dart';
import '../../support/fake_wishlist_repository.dart';
import '../../support/test_app.dart';

const _other = Account(
  id: 'user-2',
  name: 'Ben',
  email: 'ben@example.com',
  currency: 'MYR',
);

void main() {
  late FakeAuthRepository auth;
  late FakeCategoryRepository categories;
  late FakeTransactionRepository transactions;
  late FakeMoneyAccountRepository accounts;
  late FakeBudgetRepository budgets;
  late FakeSavingsRepository savings;
  late FakeBillRepository bills;
  late FakeDebtRepository debts;
  late FakeWishlistRepository wishlist;
  late FakeReminderRepository reminders;
  late FakeFileSharer sharer;
  late FakePictureReader pictures;
  late FakeWaitingTransactionRepository waiting;
  late FakeSavedCopy<List<Category>> categoriesCopy;
  late FakeSavedCopy<Loaded<SavedMonth>> overviewCopy;
  late FakeSavedCopy<Loaded<SavedTransactions>> transactionsCopy;
  late FakeSavedCopy<Loaded<SavedBudgets>> budgetsCopy;
  late DateTime now;

  /// The same things for each user, named after them. Every amount is theirs.
  void fill(String user, int amount) {
    categories.stored = [testCategory('$user food', '$user food')];
    transactions
      ..stored.clear()
      ..deleted.clear()
      ..put(
        testTransaction(
          '$user spent',
          categoryId: '$user food',
          amount: amount,
          note: user,
          moneyAccountId: '$user bank',
        ),
      )
      ..put(
        testTransaction(
          '$user before',
          categoryId: '$user food',
          amount: amount,
          date: DateTime(2026, 11, 5),
        ),
      )
      ..deleted['$user gone'] = testTransaction('$user gone', note: user);
    accounts
      ..accounts.clear()
      ..put('$user bank');
    budgets
      ..stored.clear()
      ..put('$user budget', categoryId: '$user food', limit: amount * 3);
    savings
      ..goals.clear()
      ..entries.clear()
      ..put('$user goal');
    bills
      ..bills.clear()
      ..put('$user bill');
    debts
      ..debts.clear()
      ..put('$user debt');
    wishlist
      ..wishes.clear()
      ..put('$user wish');
  }

  setUp(() {
    now = DateTime(2026, 12, 24, 15, 30);
    auth = FakeAuthRepository()..saved = testAccount;
    categories = FakeCategoryRepository();
    transactions = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(transactions);
    budgets = FakeBudgetRepository(transactions);
    savings = FakeSavingsRepository();
    bills = FakeBillRepository(transactions);
    debts = FakeDebtRepository(bills);
    wishlist = FakeWishlistRepository(transactions);
    reminders = FakeReminderRepository();
    sharer = FakeFileSharer();
    pictures = FakePictureReader();
    waiting = FakeWaitingTransactionRepository();
    categoriesCopy = FakeSavedCopy();
    overviewCopy = FakeSavedCopy();
    transactionsCopy = FakeSavedCopy();
    budgetsCopy = FakeSavedCopy();
    fill('Aina', 1000);
  });

  Future<AppPresenters> open(WidgetTester tester) async {
    await openTestApp(
      tester,
      size: const Size(360, 1400),
      auth: auth,
      categories: categories,
      transactions: transactions,
      moneyAccounts: accounts,
      budgets: budgets,
      savings: savings,
      bills: bills,
      debts: debts,
      wishlist: wishlist,
      reminders: reminders,
      sharer: sharer,
      pictures: pictures,
      opener: FakeFileOpener()..text = 'Date,Amount\n2026-12-01,-5\n',
      waiting: waiting,
      categoriesCopy: categoriesCopy,
      overviewCopy: overviewCopy,
      transactionsCopy: transactionsCopy,
      budgetsCopy: budgetsCopy,
      now: () => now,
    );
    return tester.widget<MoneySaverApp>(find.byType(MoneySaverApp)).presenters;
  }

  /// What each part of the app shows, as text that names the user.
  Map<String, String> shown(AppPresenters p) => {
    'categories': [for (final c in p.categories.state.categories) c.id].join(),
    'transactions': [for (final t in p.transactions.state.items) t.id].join(),
    'deleted': [
      for (final t in p.deletedTransactions.state.items ?? const []) t.id,
    ].join(),
    'recent choices': p.recentChoices.state.categoryIds.join(),
    'money accounts': [
      for (final a in p.moneyAccounts.state.accounts ?? const []) a.id,
    ].join(),
    'account history': [
      for (final r in p.accountHistory.state.records ?? const []) r.id,
    ].join(),
    'overview': [
      for (final t in p.overview.state.summary?.recent ?? const []) t.id,
    ].join(),
    'budgets': [
      for (final b in p.budgets.state.budgets ?? const []) b.budget.id,
    ].join(),
    'reports': [
      for (final t in p.reports.state.report?.spendingByCategory ?? const [])
        t.categoryId,
    ].join(),
    'savings': [for (final g in p.savings.state.goals ?? const []) g.id].join(),
    'bills': [for (final b in p.bills.state.bills ?? const []) b.id].join(),
    'debts': [for (final d in p.debts.state.debts ?? const []) d.id].join(),
    'wishlist': [for (final w in p.wishlist.state.wishes ?? const []) w.id]
        .join(),
    'wishlist facts': [
      for (final b in p.monthMoney.state.money?.budgets ?? const [])
        b.budget.id,
    ].join(),
  };

  /// Opens what only loads when asked.
  Future<void> openAll(
    WidgetTester tester,
    AppPresenters p,
    String user,
  ) async {
    p.accountHistory.open('$user bank');
    p.reports.setVisible(true);
    p.monthMoney.reload();
    p.forecast.reload();
    p.affordability.open();
    await tester.pumpAndSettle();
  }

  testWidgets('the next user on a phone sees only their own data', (
    tester,
  ) async {
    final p = await open(tester);
    await openAll(tester, p, 'Aina');
    for (final MapEntry(key: part, value: text) in shown(p).entries) {
      expect(text, contains('Aina'), reason: part);
    }
    expect(p.forecast.state.forecast, isNotNull);
    expect(p.affordability.state.averageSpending, 1000);
    // What is only kept in memory.
    p.affordability.check(
      const AffordabilityDraft(
        income: 500000,
        livingCosts: 0,
        repayments: 0,
        instalment: 1,
      ),
    );
    await p.advice.agree();
    await p.advice.ask(AdviceQuestion.values.first);
    await p.wishChat.agree();
    const item = WishChatItem(
      name: 'Chair',
      kind: WishKind.want,
      daysWaited: 1,
      waitDays: 7,
    );
    await p.wishChat.send('w', item, 'Hi');
    p.export.setMonth(DateTime(2026, 11));
    await p.csvImport.chooseFile('MYR');
    pictures.error = const AppFailure('unreadable');
    await p.scan.scan(camera: false);
    transactions.changeError = const OfflineFailure();
    await p.transactions.save(
      TransactionDraft(
        type: EntryType.expense,
        categoryId: 'Aina food',
        amount: 5,
        date: DateTime(2026, 12, 24),
      ),
    );
    await tester.pumpAndSettle();
    expect(p.advice.state.answers, isNotEmpty);
    expect(p.wishChat.state.of('w').messages, isNotEmpty);
    expect(p.export.state.month, isNotNull);
    expect(p.csvImport.state.file, isNotNull);
    expect(p.scan.state.error, isNotNull);
    expect(p.waiting.state.items, hasLength(1));

    await p.auth.signOut();
    await tester.pumpAndSettle();
    void nothingLeft() {
      expect(p.forecast.state.forecast, isNull);
      expect(p.affordability.state.result, isNull);
      expect(p.affordability.state.averageSpending, isNull);
      expect(p.advice.state.answers, isEmpty);
      expect(p.wishChat.state.of('w').messages, isEmpty);
      expect(p.export.state.month, isNull);
      expect(p.csvImport.state.file, isNull);
      expect(p.scan.state.error, isNull);
      expect(p.waiting.state.all, isEmpty);
    }

    nothingLeft();
    for (final MapEntry(key: part, value: text) in shown(p).entries) {
      expect(text, isEmpty, reason: part);
    }
    expect(waiting.stored, isEmpty);
    for (final copy in [
      categoriesCopy,
      overviewCopy,
      transactionsCopy,
      budgetsCopy,
    ]) {
      expect(copy.value, isNull);
    }
    expect(sharer.deletions, 1, reason: 'exported files');

    fill('Ben', 7000);
    transactions.changeError = null;
    auth.next = _other;
    await p.auth.signIn(_other.email, 'password');
    await tester.pumpAndSettle();
    expect(p.auth.state.account?.id, _other.id);
    nothingLeft();
    await openAll(tester, p, 'Ben');
    for (final MapEntry(key: part, value: text) in shown(p).entries) {
      expect(text, contains('Ben'), reason: part);
      expect(text, isNot(contains('Aina')), reason: part);
    }
    expect(p.affordability.state.averageSpending, 7000);
    expect(p.forecast.state.forecast, isNotNull);
    expect(categoriesCopy.owner, _other.id);
    expect(await p.advice.hasAgreed(), isFalse);
    expect(await p.wishChat.hasAgreed(), isFalse);
  });

  testWidgets('a new user without a connection sees nothing of the last one', (
    tester,
  ) async {
    final p = await open(tester);
    await p.auth.signOut();
    await tester.pumpAndSettle();
    const down = OfflineFailure();
    categories.error = down;
    transactions.loadError = down;
    accounts.loadError = down;
    budgets.loadError = down;
    savings.loadError = down;
    bills.loadError = down;
    debts.loadError = down;
    wishlist.loadError = down;
    auth.next = _other;
    await p.auth.signIn(_other.email, 'password');
    await tester.pumpAndSettle();
    final parts = shown(p)
      // These fakes read the stores directly and cannot fail here.
      ..remove('overview')
      ..remove('deleted')
      ..remove('reports');
    for (final MapEntry(key: part, value: text) in parts.entries) {
      expect(text, isEmpty, reason: part);
    }
  });

  group('returning to the app', () {
    testWidgets('loads everything changed on another device', (tester) async {
      final p = await open(tester);
      await openAll(tester, p, 'Aina');
      // The same user, with other data.
      fill('Tablet', 7000);
      transactions.put(
        testTransaction(
          'Tablet at the bank',
          categoryId: 'Tablet food',
          moneyAccountId: 'Aina bank',
        ),
      );
      accounts.put('Aina bank');
      final before = p.forecast.state.forecast;
      p.resume();
      await tester.pumpAndSettle();
      for (final MapEntry(key: part, value: text) in shown(p).entries) {
        expect(text, contains('Tablet'), reason: part);
      }
      expect(p.forecast.state.forecast, isNot(same(before)));
    });

    testWidgets('checks budget alerts and the permission', (tester) async {
      reminders.settings = reminders.settings.copyWith(budgets: true);
      final p = await open(tester);
      expect(reminders.alerts, isEmpty);
      transactions.put(
        testTransaction('big', categoryId: 'Aina food', amount: 9000),
      );
      p.resume();
      await tester.pumpAndSettle();
      expect(reminders.alerts, hasLength(1));
      reminders.permission = false;
      p.resume();
      await tester.pumpAndSettle();
      expect(p.reminders.state.blocked, isTrue);
    });

    testWidgets('reads the reminder settings again after a failure', (
      tester,
    ) async {
      reminders
        ..settings = reminders.settings.copyWith(enabled: true)
        ..settingsError = StateError('locked');
      final p = await open(tester);
      expect(reminders.schedules, isEmpty, reason: 'they stay as they are');
      reminders.settingsError = null;
      p.resume();
      await tester.pumpAndSettle();
      expect(reminders.schedules.last, isNotEmpty);
    });

    testWidgets('moves on to a new month', (tester) async {
      final p = await open(tester);
      now = DateTime(2027, 1, 1, 8);
      transactions.put(
        testTransaction('january', date: now, categoryId: 'Aina food'),
      );
      p.resume();
      await tester.pumpAndSettle();
      final january = DateTime(2027);
      expect(p.overview.state.month, january);
      expect(p.overview.state.summary!.recent.single.id, 'january');
      expect(p.budgets.state.month, january);
      expect(p.transactions.state.items.single.id, 'january');
    });

    testWidgets('keeps another month that is on show, and a search', (
      tester,
    ) async {
      final p = await open(tester);
      final november = DateTime(2026, 11);
      p.overview.showMonth(november);
      p.budgets.showMonth(november);
      p.transactions.setFilter(TransactionFilter(month: november, query: 'x'));
      await tester.pumpAndSettle();
      now = DateTime(2027, 1, 1, 8);
      p.resume();
      await tester.pumpAndSettle();
      expect(p.overview.state.month, november);
      expect(p.budgets.state.month, november);
      expect(p.transactions.state.filter.month, november);
      expect(p.transactions.state.filter.query, 'x');
    });
  });
}
