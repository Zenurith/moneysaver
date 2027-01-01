import 'dart:async';

import '../../features/advice/model/advice_repository.dart';
import '../../features/advice/model/wish_chat.dart';
import '../../features/advice/presenter/advice_presenter.dart';
import '../../features/advice/presenter/wish_chat_presenter.dart';
import '../../features/affordability/presenter/affordability_presenter.dart';
import '../../features/appearance/model/appearance_repository.dart';
import '../../features/appearance/presenter/appearance_presenter.dart';
import '../../features/auth/model/auth_repository.dart';
import '../../features/auth/presenter/auth_presenter.dart';
import '../../features/bills/model/bill.dart';
import '../../features/bills/model/bill_repository.dart';
import '../../features/bills/presenter/bill_presenter.dart';
import '../../features/budgets/model/budget.dart';
import '../../features/budgets/model/budget_alert_repository.dart';
import '../../features/budgets/model/budget_repository.dart';
import '../../features/budgets/presenter/budget_alert_presenter.dart';
import '../../features/budgets/presenter/budget_presenter.dart';
import '../../features/categories/model/category.dart';
import '../../features/categories/model/category_repository.dart';
import '../../features/categories/presenter/category_presenter.dart';
import '../../features/csv_import/model/file_opener.dart';
import '../../features/csv_import/model/import_repository.dart';
import '../../features/csv_import/presenter/csv_import_presenter.dart';
import '../../features/debts/model/debt.dart';
import '../../features/debts/model/debt_repository.dart';
import '../../features/debts/presenter/debt_presenter.dart';
import '../../features/export/model/file_sharer.dart';
import '../../features/export/presenter/export_presenter.dart';
import '../../features/forecast/presenter/cash_forecast_presenter.dart';
import '../../features/money_accounts/model/money_account.dart';
import '../../features/money_accounts/model/money_account_repository.dart';
import '../../features/money_accounts/presenter/account_history_presenter.dart';
import '../../features/money_accounts/presenter/money_account_presenter.dart';
import '../../features/overview/model/month_summary.dart';
import '../../features/overview/model/overview_repository.dart';
import '../../features/overview/presenter/overview_presenter.dart';
import '../../features/reminders/model/reminder_repository.dart';
import '../../features/reminders/presenter/reminder_presenter.dart';
import '../../features/reports/model/report_repository.dart';
import '../../features/reports/presenter/report_presenter.dart';
import '../../features/savings/model/savings_goal.dart';
import '../../features/savings/model/savings_repository.dart';
import '../../features/savings/presenter/savings_presenter.dart';
import '../../features/scan/model/picture_text.dart';
import '../../features/scan/presenter/scan_presenter.dart';
import '../../features/transactions/model/deleted_transaction.dart';
import '../../features/transactions/model/transaction.dart';
import '../../features/transactions/model/transaction_repository.dart';
import '../../features/transactions/model/waiting_transaction.dart';
import '../../features/transactions/presenter/deleted_transaction_presenter.dart';
import '../../features/transactions/presenter/recent_choices_presenter.dart';
import '../../features/transactions/presenter/transaction_presenter.dart';
import '../../features/transactions/presenter/waiting_transaction_presenter.dart';
import '../../features/wishlist/model/wish.dart';
import '../../features/wishlist/model/wishlist_repository.dart';
import '../../features/wishlist/presenter/month_money_presenter.dart';
import '../../features/wishlist/presenter/wishlist_presenter.dart';
import '../model/saved_copy.dart';
import 'presenter.dart';

/// Owns every presenter and relays events between them.
class AppPresenters {
  final AppearancePresenter appearance;
  final AuthPresenter auth;
  final CategoryPresenter categories;
  final WaitingTransactionPresenter waiting;
  late final TransactionPresenter transactions;
  final DeletedTransactionPresenter deletedTransactions;
  final RecentChoicesPresenter recentChoices;
  late final ScanPresenter scan;
  final MoneyAccountPresenter moneyAccounts;
  final AccountHistoryPresenter accountHistory;
  final OverviewPresenter overview;
  final BudgetPresenter budgets;
  final BudgetAlertPresenter budgetAlerts;
  final ReportPresenter reports;
  final SavingsPresenter savings;
  final BillPresenter bills;
  final DebtPresenter debts;
  final WishlistPresenter wishlist;
  final MonthMoneyPresenter monthMoney;
  final CashForecastPresenter forecast;
  final ReminderPresenter reminders;
  final ExportPresenter export;
  final CsvImportPresenter csvImport;
  final AffordabilityPresenter affordability;
  final AdvicePresenter advice;
  final WishChatPresenter wishChat;
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Runs only while something waits for a connection and the app is in front.
  Timer? _retry;
  bool _hidden = false, _wasOffline = false;

  /// The current month when last checked, to notice that a new one began.
  late DateTime _month;

  AppPresenters({
    required AuthRepository authRepository,
    required CategoryRepository categoryRepository,
    required TransactionRepository transactionRepository,
    required DeletedTransactionRepository deletedTransactionRepository,
    required MoneyAccountRepository moneyAccountRepository,
    required OverviewRepository overviewRepository,
    required BudgetRepository budgetRepository,
    required BudgetAlertRepository budgetAlertRepository,
    required ReportRepository reportRepository,
    required SavingsRepository savingsRepository,
    required BillRepository billRepository,
    required DebtRepository debtRepository,
    required WishlistRepository wishlistRepository,
    required ReminderRepository reminderRepository,
    required AppearanceRepository appearanceRepository,
    required FileSharer fileSharer,
    required FileOpener fileOpener,
    required PictureReader pictureReader,
    required ImportRepository importRepository,
    required AdviceRepository adviceRepository,
    required AdviceConsentRepository adviceConsentRepository,
    required WishChatRepository wishChatRepository,
    required AdviceConsentRepository wishChatConsentRepository,
    required WaitingTransactionRepository waitingTransactionRepository,
    required SavedCopy<List<Category>> categoriesCopy,
    required SavedCopy<Loaded<List<MoneyAccount>>> moneyAccountsCopy,
    required SavedCopy<Loaded<SavedMonth>> overviewCopy,
    required SavedCopy<Loaded<SavedTransactions>> transactionsCopy,
    required SavedCopy<Loaded<SavedBudgets>> budgetsCopy,
    required SavedCopy<Loaded<List<Bill>>> billsCopy,
    required SavedCopy<Loaded<List<SavingsGoal>>> goalsCopy,
    required SavedCopy<Loaded<List<Debt>>> debtsCopy,
    required SavedCopy<Loaded<List<Wish>>> wishesCopy,
    required SavedCopy<List<Transaction>> recentTransactionsCopy,
    DateTime Function()? now,
  }) : appearance = AppearancePresenter(appearanceRepository),
       auth = AuthPresenter(authRepository),
       categories = CategoryPresenter(categoryRepository, copy: categoriesCopy),
       waiting = WaitingTransactionPresenter(
         waitingTransactionRepository,
         transactionRepository,
       ),
       deletedTransactions = DeletedTransactionPresenter(
         deletedTransactionRepository,
       ),
       recentChoices = RecentChoicesPresenter(
         transactionRepository,
         copy: recentTransactionsCopy,
       ),
       moneyAccounts = MoneyAccountPresenter(
         moneyAccountRepository,
         now: now,
         copy: moneyAccountsCopy,
       ),
       accountHistory = AccountHistoryPresenter(moneyAccountRepository),
       overview = OverviewPresenter(
         overviewRepository,
         now: now,
         copy: overviewCopy,
       ),
       budgets = BudgetPresenter(budgetRepository, now: now, copy: budgetsCopy),
       budgetAlerts = BudgetAlertPresenter(
         budgetRepository,
         budgetAlertRepository,
         now: now,
       ),
       reports = ReportPresenter(reportRepository, now: now),
       savings = SavingsPresenter(savingsRepository, now: now, copy: goalsCopy),
       bills = BillPresenter(billRepository, now: now, copy: billsCopy),
       debts = DebtPresenter(
         debtRepository,
         reportRepository,
         now: now,
         copy: debtsCopy,
       ),
       wishlist = WishlistPresenter(
         wishlistRepository,
         now: now,
         copy: wishesCopy,
       ),
       monthMoney = MonthMoneyPresenter(
         overviewRepository,
         budgetRepository,
         billRepository,
         savingsRepository,
         now: now,
       ),
       forecast = CashForecastPresenter(
         moneyAccountRepository,
         billRepository,
         reportRepository,
         now: now,
       ),
       reminders = ReminderPresenter(reminderRepository, now: now),
       export = ExportPresenter(
         transactionRepository,
         categoryRepository,
         moneyAccountRepository,
         fileSharer,
         now: now,
       ),
       csvImport = CsvImportPresenter(
         importRepository,
         fileOpener,
         transactionRepository,
         categoryRepository,
         moneyAccountRepository,
         now: now,
       ),
       affordability = AffordabilityPresenter(reportRepository, now: now),
       advice = AdvicePresenter(adviceRepository, adviceConsentRepository),
       wishChat = WishChatPresenter(
         wishChatRepository,
         wishChatConsentRepository,
       ) {
    _month = _currentMonth;
    transactions = TransactionPresenter(
      transactionRepository,
      now: now,
      keeper: waiting,
      copy: transactionsCopy,
    );
    scan = ScanPresenter(
      pictureReader,
      transactionRepository,
      now: now,
      keeper: waiting,
    );
    _subscriptions.addAll([
      auth.states.listen((state) {
        categories.setAccount(state.account?.id);
        waiting.setAccount(state.account?.id);
        transactions.setAccount(state.account?.id);
        deletedTransactions.setAccount(state.account?.id);
        recentChoices.setAccount(state.account?.id);
        scan.setAccount(state.account?.id);
        moneyAccounts.setAccount(state.account?.id);
        accountHistory.setAccount(state.account?.id);
        overview.setAccount(state.account?.id);
        budgets.setAccount(state.account?.id);
        reports.setAccount(state.account?.id);
        savings.setAccount(state.account?.id);
        bills.setAccount(state.account?.id);
        debts.setAccount(state.account?.id);
        wishlist.setAccount(state.account?.id);
        monthMoney.setAccount(state.account?.id);
        forecast.setAccount(state.account?.id);
        export.setAccount(state.account?.id);
        csvImport.setAccount(state.account?.id);
        affordability.setAccount(state.account?.id);
        advice.setAccount(state.account?.id);
        wishChat.setAccount(state.account?.id);
        // While starting, or offline at the start, reminders stay as they are.
        if (!state.starting) {
          reminders.setAccount(state.account?.id);
          budgetAlerts.setAccount(state.account?.id);
        }
        final back = _wasOffline && !state.offline && state.account != null;
        _wasOffline = state.offline;
        _updateRetry();
        if (back) _reloadAll();
      }),
      auth.effects.listen((effect) {
        if (effect is AccountLeft) waiting.forget(effect.id);
      }),
      waiting.states.listen((_) => _updateRetry()),
      waiting.effects.listen((effect) {
        _transactionsChanged(effect);
        // These may have failed to load without a connection.
        if (effect is DataChanged) categories.reload();
      }),
      affordability.states.listen((state) => advice.setResult(state.result)),
      bills.states.listen((state) {
        // Reminders stay as they are until the real bills load.
        reminders.setBills(state.fromCopy ? null : state.bills);
        _checkDebtsOfBills();
      }),
      wishlist.states.listen((state) {
        reminders.setWishes(
          state.fromCopy || state.wishes == null
              ? (state.loadError == null ? null : const [])
              : state.wishes,
        );
        _checkGoalsOfWishes();
      }),
      savings.effects.listen((effect) {
        // Only once the wishlist has been opened.
        if (effect is DataChanged && monthMoney.state.money != null) {
          monthMoney.reload();
        }
      }),
      reminders.states.listen(
        (state) => budgetAlerts.setEnabled(state.settings?.budgets ?? false),
      ),
      categories.states.listen((state) {
        // Empty until loaded.
        if (state.categories.isEmpty) return;
        budgetAlerts.setCategoryNames({
          for (final category in state.categories) category.id: category.name,
        });
      }),
      transactions.effects.listen((effect) {
        if (effect is! DataChanged) return;
        recentChoices.reload();
        moneyAccounts.reload();
        accountHistory.reload();
        overview.reload();
        budgets.reload();
        budgetAlerts.check();
        reports.invalidate();
        // It may have been the payment of a debt, or of a wishlist item.
        debts.reload();
        wishlist.reload();
      }),
      deletedTransactions.effects.listen((effect) {
        if (effect is! DataChanged) return;
        // Its category may be back too, and it may have paid a bill or a debt
        // or bought a wishlist item.
        categories.reload();
        _transactionsChanged(effect);
        bills.reload();
        debts.reload();
        wishlist.reload();
      }),
      csvImport.effects.listen((effect) {
        if (effect is! DataChanged) return;
        // It may have added categories.
        categories.reload();
        _transactionsChanged(effect);
      }),
      budgets.effects.listen((effect) {
        if (effect is DataChanged) budgetAlerts.check();
      }),
      bills.effects.listen((effect) {
        _transactionsChanged(effect);
        if (effect is DataChanged) debts.reload(afterPayment: true);
      }),
      debts.effects.listen((effect) {
        _transactionsChanged(effect);
        // Undoing the payment of a bill makes it due again.
        if (effect is DataChanged || effect is BillsChanged) bills.reload();
      }),
      moneyAccounts.states.listen((_) => _dropDeletedAccountFilter()),
      moneyAccounts.effects.listen((effect) {
        if (effect is BalancesChanged) accountHistory.reload();
        if (effect is! DataChanged) return;
        // Transactions of a deleted money account no longer name it.
        transactions.reload();
        recentChoices.reload();
        overview.reload();
      }),
      wishlist.effects.listen((effect) {
        _transactionsChanged(effect);
        if (effect is DataChanged) monthMoney.reload();
      }),
      categories.effects.listen((effect) {
        if (effect is! DataChanged) return;
        _dropDeletedCategoryFilter();
        // Deleting a category deletes its budgets.
        budgets.reload();
        budgetAlerts.check();
      }),
    ]);
  }

  void _updateRetry() {
    final needed =
        !_hidden &&
        (auth.state.offline ||
            waiting.state.offline && waiting.state.worthRetrying);
    if (!needed) {
      _retry?.cancel();
      _retry = null;
      return;
    }
    _retry ??= Timer.periodic(const Duration(seconds: 30), (_) => _reconnect());
  }

  void _reconnect() {
    if (auth.state.offline) auth.check();
    waiting.send();
  }

  /// The app was opened without a connection, so nothing has loaded.
  void _reloadAll() {
    _transactionsChanged(const DataChanged());
    categories.reload();
    savings.reload();
    bills.reload();
    debts.reload();
    wishlist.reload();
    deletedTransactions.reload();
  }

  /// Paying a bill or a debt, buying a wishlist item, an import, or restoring a
  /// deleted transaction changes the transactions.
  void _transactionsChanged(PresentationEffect effect) {
    if (effect is! DataChanged) return;
    transactions.reload();
    recentChoices.reload();
    moneyAccounts.reload();
    accountHistory.reload();
    overview.reload();
    budgets.reload();
    budgetAlerts.check();
    reports.invalidate();
  }

  /// The database unlinks a debt when its bill is deleted, and gives it the
  /// amount of a monthly bill.
  void _checkDebtsOfBills() {
    final BillState(bills: loaded, :loading) = bills.state;
    if (loaded == null || loading) return;
    if (bills.state.fromCopy || debts.state.fromCopy) return;
    final byId = {for (final bill in loaded) bill.id: bill};
    final outdated = debts.state.debts?.any((debt) {
      if (debt.billId == null) return false;
      final bill = byId[debt.billId];
      return bill == null ||
          (bill.repeat == BillRepeat.monthly &&
              bill.amount != debt.monthlyPayment);
    });
    if (outdated ?? false) debts.reload();
  }

  /// The database gives a goal the price of its wishlist item, and unlinks it
  /// when the item is bought, skipped or deleted.
  void _checkGoalsOfWishes() {
    final WishlistState(:wishes, :loading) = wishlist.state;
    if (wishes == null || loading) return;
    if (wishlist.state.fromCopy || savings.state.fromCopy) return;
    final outdated = savings.state.goals?.any((goal) {
      final id = goal.wishId;
      if (id == null) return false;
      final wish = wishlist.state.find(id);
      return wish == null ||
          wish.status != WishStatus.waiting ||
          wish.price != goal.target;
    });
    if (outdated ?? false) savings.reload();
  }

  void _dropDeletedCategoryFilter() {
    final filter = transactions.state.filter;
    if (filter.categoryId != null &&
        !categories.state.categories.any((c) => c.id == filter.categoryId)) {
      transactions.setFilter(filter.copyWith(categoryId: () => null));
    }
  }

  void _dropDeletedAccountFilter() {
    final filter = transactions.state.filter;
    final accounts = moneyAccounts.state.accounts;
    if (accounts != null &&
        // An old copy may not have an account added since.
        !moneyAccounts.state.fromCopy &&
        filter.moneyAccountId != null &&
        !accounts.any((account) => account.id == filter.moneyAccountId)) {
      transactions.setFilter(filter.copyWith(moneyAccountId: () => null));
    }
  }

  Future<void> initialize() async {
    unawaited(reminders.load());
    await auth.restore();
  }

  DateTime get _currentMonth =>
      DateTime(overview.today.year, overview.today.month);

  /// Moves the tabs that show the current month to the one that began since. A
  /// tab with another month stays there, because the user chose it.
  void _followMonth() {
    final previous = _month, current = _currentMonth;
    if (previous == current) return;
    _month = current;
    if (overview.state.month == previous) overview.showMonth(current);
    if (budgets.state.month == previous) budgets.showMonth(current);
    final filter = transactions.state.filter;
    if (filter.month == previous) {
      transactions.setFilter(filter.copyWith(month: () => current));
    }
  }

  /// Call when the app returns to the front. Bills may have been paid or money
  /// spent on another device, and a new month, a due date or the end of a
  /// wishlist wait may have come.
  void resume() {
    _hidden = false;
    _updateRetry();
    _reconnect();
    _followMonth();
    _transactionsChanged(const DataChanged());
    bills.reload();
    debts.reload();
    wishlist.reload();
    deletedTransactions.reload();
    // Only once the wishlist has been opened.
    if (monthMoney.state.money != null) monthMoney.reload();
    // Only once the forecast has been opened.
    if (forecast.state.forecast != null) forecast.reload();
    reminders.checkPermission();
  }

  /// Call when the app leaves the front. Nothing is sent meanwhile.
  void pause() {
    _hidden = true;
    _updateRetry();
  }

  void dispose() {
    _retry?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    appearance.dispose();
    auth.dispose();
    categories.dispose();
    waiting.dispose();
    transactions.dispose();
    deletedTransactions.dispose();
    recentChoices.dispose();
    scan.dispose();
    moneyAccounts.dispose();
    accountHistory.dispose();
    overview.dispose();
    budgets.dispose();
    budgetAlerts.dispose();
    reports.dispose();
    savings.dispose();
    bills.dispose();
    debts.dispose();
    wishlist.dispose();
    monthMoney.dispose();
    forecast.dispose();
    reminders.dispose();
    export.dispose();
    csvImport.dispose();
    affordability.dispose();
    advice.dispose();
    wishChat.dispose();
  }
}
