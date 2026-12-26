import 'dart:async';

import '../../features/advice/model/advice_repository.dart';
import '../../features/advice/presenter/advice_presenter.dart';
import '../../features/affordability/presenter/affordability_presenter.dart';
import '../../features/appearance/model/appearance_repository.dart';
import '../../features/appearance/presenter/appearance_presenter.dart';
import '../../features/auth/model/auth_repository.dart';
import '../../features/auth/presenter/auth_presenter.dart';
import '../../features/bills/model/bill_repository.dart';
import '../../features/bills/presenter/bill_presenter.dart';
import '../../features/budgets/model/budget_repository.dart';
import '../../features/budgets/presenter/budget_presenter.dart';
import '../../features/categories/model/category_repository.dart';
import '../../features/categories/presenter/category_presenter.dart';
import '../../features/export/model/file_sharer.dart';
import '../../features/export/presenter/export_presenter.dart';
import '../../features/overview/model/overview_repository.dart';
import '../../features/overview/presenter/overview_presenter.dart';
import '../../features/reminders/model/reminder_repository.dart';
import '../../features/reminders/presenter/reminder_presenter.dart';
import '../../features/reports/model/report_repository.dart';
import '../../features/reports/presenter/report_presenter.dart';
import '../../features/savings/model/savings_repository.dart';
import '../../features/savings/presenter/savings_presenter.dart';
import '../../features/transactions/model/transaction_repository.dart';
import '../../features/transactions/presenter/frequent_categories_presenter.dart';
import '../../features/transactions/presenter/transaction_presenter.dart';
import '../../features/wishlist/model/wishlist_repository.dart';
import '../../features/wishlist/presenter/month_money_presenter.dart';
import '../../features/wishlist/presenter/wishlist_presenter.dart';
import 'presenter.dart';

/// Owns every presenter and relays events between them.
class AppPresenters {
  final AppearancePresenter appearance;
  final AuthPresenter auth;
  final CategoryPresenter categories;
  final TransactionPresenter transactions;
  final FrequentCategoriesPresenter frequentCategories;
  final OverviewPresenter overview;
  final BudgetPresenter budgets;
  final ReportPresenter reports;
  final SavingsPresenter savings;
  final BillPresenter bills;
  final WishlistPresenter wishlist;
  final MonthMoneyPresenter monthMoney;
  final ReminderPresenter reminders;
  final ExportPresenter export;
  final AffordabilityPresenter affordability;
  final AdvicePresenter advice;
  final _subscriptions = <StreamSubscription<Object?>>[];

  AppPresenters({
    required AuthRepository authRepository,
    required CategoryRepository categoryRepository,
    required TransactionRepository transactionRepository,
    required OverviewRepository overviewRepository,
    required BudgetRepository budgetRepository,
    required ReportRepository reportRepository,
    required SavingsRepository savingsRepository,
    required BillRepository billRepository,
    required WishlistRepository wishlistRepository,
    required ReminderRepository reminderRepository,
    required AppearanceRepository appearanceRepository,
    required FileSharer fileSharer,
    required AdviceRepository adviceRepository,
    required AdviceConsentRepository adviceConsentRepository,
    DateTime Function()? now,
  }) : appearance = AppearancePresenter(appearanceRepository),
       auth = AuthPresenter(authRepository),
       categories = CategoryPresenter(categoryRepository),
       transactions = TransactionPresenter(transactionRepository, now: now),
       frequentCategories = FrequentCategoriesPresenter(transactionRepository),
       overview = OverviewPresenter(overviewRepository, now: now),
       budgets = BudgetPresenter(budgetRepository, now: now),
       reports = ReportPresenter(reportRepository, now: now),
       savings = SavingsPresenter(savingsRepository, now: now),
       bills = BillPresenter(billRepository, now: now),
       wishlist = WishlistPresenter(wishlistRepository, now: now),
       monthMoney = MonthMoneyPresenter(
         overviewRepository,
         budgetRepository,
         billRepository,
         now: now,
       ),
       reminders = ReminderPresenter(reminderRepository, now: now),
       export = ExportPresenter(
         transactionRepository,
         categoryRepository,
         fileSharer,
         now: now,
       ),
       affordability = AffordabilityPresenter(reportRepository, now: now),
       advice = AdvicePresenter(adviceRepository, adviceConsentRepository) {
    _subscriptions.addAll([
      auth.states.listen((state) {
        categories.setAccount(state.account?.id);
        transactions.setAccount(state.account?.id);
        frequentCategories.setAccount(state.account?.id);
        overview.setAccount(state.account?.id);
        budgets.setAccount(state.account?.id);
        reports.setAccount(state.account?.id);
        savings.setAccount(state.account?.id);
        bills.setAccount(state.account?.id);
        wishlist.setAccount(state.account?.id);
        monthMoney.setAccount(state.account?.id);
        export.setAccount(state.account?.id);
        affordability.setAccount(state.account?.id);
        advice.setAccount(state.account?.id);
        // While starting, or offline at the start, reminders stay as they are.
        if (!state.starting) reminders.setAccount(state.account?.id);
      }),
      affordability.states.listen((state) => advice.setResult(state.result)),
      bills.states.listen((state) => reminders.setBills(state.bills)),
      wishlist.states.listen(
        (state) => reminders.setWishes(
          state.wishes ?? (state.loadError == null ? null : const []),
        ),
      ),
      transactions.effects.listen((effect) {
        if (effect is! DataChanged) return;
        frequentCategories.reload();
        overview.reload();
        budgets.reload();
        reports.invalidate();
      }),
      bills.effects.listen(_transactionsChanged),
      wishlist.effects.listen((effect) {
        _transactionsChanged(effect);
        if (effect is DataChanged) monthMoney.reload();
      }),
      categories.effects.listen((effect) {
        if (effect is! DataChanged) return;
        _dropDeletedCategoryFilter();
        // Deleting a category deletes its budgets.
        budgets.reload();
      }),
    ]);
  }

  /// Paying a bill or buying a wishlist item changes the transactions.
  void _transactionsChanged(PresentationEffect effect) {
    if (effect is! DataChanged) return;
    transactions.reload();
    frequentCategories.reload();
    overview.reload();
    budgets.reload();
    reports.invalidate();
  }

  void _dropDeletedCategoryFilter() {
    final filter = transactions.state.filter;
    if (filter.categoryId != null &&
        !categories.state.categories.any((c) => c.id == filter.categoryId)) {
      transactions.setFilter(filter.copyWith(categoryId: () => null));
    }
  }

  Future<void> initialize() async {
    unawaited(reminders.load());
    await auth.restore();
  }

  /// Call when the app returns to the front. Bills may have been paid on
  /// another device, or be due by now, and a wishlist wait may be over.
  void resume() {
    bills.reload();
    wishlist.reload();
    // Only once the wishlist has been opened.
    if (monthMoney.state.money != null) monthMoney.reload();
    reminders.checkPermission();
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    appearance.dispose();
    auth.dispose();
    categories.dispose();
    transactions.dispose();
    frequentCategories.dispose();
    overview.dispose();
    budgets.dispose();
    reports.dispose();
    savings.dispose();
    bills.dispose();
    wishlist.dispose();
    monthMoney.dispose();
    reminders.dispose();
    export.dispose();
    affordability.dispose();
    advice.dispose();
  }
}
