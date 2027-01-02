import 'dart:ui' show GestureSettings;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/app_presenters.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';
import 'package:pratical/features/overview/model/month_summary.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/scan/model/picture_text.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/main.dart';

import 'fake_advice_repository.dart';
import 'fake_appearance_repository.dart';
import 'fake_auth_repository.dart';
import 'fake_bill_repository.dart';
import 'fake_budget_repository.dart';
import 'fake_category_repository.dart';
import 'fake_debt_repository.dart';
import 'fake_deleted_transaction_repository.dart';
import 'fake_device.dart';
import 'fake_file_opener.dart';
import 'fake_file_sharer.dart';
import 'fake_import_repository.dart';
import 'fake_money_account_repository.dart';
import 'fake_overview_repository.dart';
import 'fake_picture_reader.dart';
import 'fake_reminder_repository.dart';
import 'fake_report_repository.dart';
import 'fake_savings_repository.dart';
import 'fake_transaction_repository.dart';
import 'fake_wishlist_repository.dart';

/// Opens the whole app with fakes, on 24 December 2026 unless [now] says
/// otherwise.
Future<void> openTestApp(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  FakeAuthRepository? auth,
  FakeCategoryRepository? categories,
  FakeTransactionRepository? transactions,
  FakeDeletedTransactionRepository? deleted,
  FakeMoneyAccountRepository? moneyAccounts,
  FakeOverviewRepository? overview,
  FakeBudgetRepository? budgets,
  FakeReportRepository? reports,
  FakeSavingsRepository? savings,
  FakeBillRepository? bills,
  FakeDebtRepository? debts,
  FakeWishlistRepository? wishlist,
  FakeReminderRepository? reminders,
  FakeFileSharer? sharer,
  FakeFileOpener? opener,
  PictureReader? pictures,
  FakeAppearanceRepository? appearance,
  FakeAdviceRepository? advice,
  FakeAdviceConsentRepository? consent,
  FakeWishChatRepository? chat,
  FakeAdviceConsentRepository? chatConsent,
  FakeWaitingTransactionRepository? waiting,
  FakeSavedCopy<List<Category>>? categoriesCopy,
  FakeSavedCopy<Loaded<List<MoneyAccount>>>? moneyAccountsCopy,
  FakeSavedCopy<Loaded<SavedMonth>>? overviewCopy,
  FakeSavedCopy<Loaded<SavedTransactions>>? transactionsCopy,
  FakeSavedCopy<Loaded<SavedBudgets>>? budgetsCopy,
  FakeSavedCopy<Loaded<List<Bill>>>? billsCopy,
  FakeSavedCopy<Loaded<List<SavingsGoal>>>? goalsCopy,
  FakeSavedCopy<Loaded<List<Debt>>>? debtsCopy,
  FakeSavedCopy<Loaded<List<Wish>>>? wishesCopy,
  FakeSavedCopy<List<Transaction>>? recentCopy,
  DateTime Function()? now,
}) async {
  final stored = transactions ?? FakeTransactionRepository();
  final storedBills = bills ?? FakeBillRepository(stored);
  final storedCategories = categories ?? FakeCategoryRepository();
  final notifications = reminders ?? FakeReminderRepository();
  // The same clock on every phone. Set before the size, which makes the app read it.
  tester.platformDispatcher.alwaysUse24HourFormatTestValue = false;
  addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  // On a real phone, its bars and keyboard are measured for its own screen, and
  // would cover most of this one.
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  tester.view.viewInsets = FakeViewPadding.zero;
  // So is how far a finger moves before it drags.
  tester.view.gestureSettings = const GestureSettings(
    physicalTouchSlop: kTouchSlop,
  );
  addTearDown(tester.view.reset);
  // Tests on a phone start with its real keyboard.
  if (!tester.testTextInput.isRegistered) {
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
  }
  await tester.pumpWidget(
    MoneySaverApp(
      presenters: AppPresenters(
        authRepository: auth ?? (FakeAuthRepository()..saved = testAccount),
        categoryRepository: storedCategories,
        transactionRepository: stored,
        deletedTransactionRepository:
            deleted ?? FakeDeletedTransactionRepository(stored),
        moneyAccountRepository:
            moneyAccounts ?? FakeMoneyAccountRepository(stored),
        overviewRepository: overview ?? FakeOverviewRepository(stored),
        budgetRepository: budgets ?? FakeBudgetRepository(stored),
        reportRepository: reports ?? FakeReportRepository(stored),
        savingsRepository: savings ?? FakeSavingsRepository(),
        billRepository: storedBills,
        debtRepository: debts ?? FakeDebtRepository(storedBills),
        wishlistRepository: wishlist ?? FakeWishlistRepository(stored),
        reminderRepository: notifications,
        budgetAlertRepository: notifications,
        appearanceRepository: appearance ?? FakeAppearanceRepository(),
        fileSharer: sharer ?? FakeFileSharer(),
        fileOpener: opener ?? FakeFileOpener(),
        pictureReader: pictures ?? FakePictureReader(),
        importRepository: FakeImportRepository(stored, storedCategories),
        adviceRepository: advice ?? FakeAdviceRepository(),
        adviceConsentRepository: consent ?? FakeAdviceConsentRepository(),
        wishChatRepository: chat ?? FakeWishChatRepository(),
        wishChatConsentRepository: chatConsent ?? FakeAdviceConsentRepository(),
        waitingTransactionRepository:
            waiting ?? FakeWaitingTransactionRepository(),
        categoriesCopy: categoriesCopy ?? FakeSavedCopy(),
        moneyAccountsCopy: moneyAccountsCopy ?? FakeSavedCopy(),
        overviewCopy: overviewCopy ?? FakeSavedCopy(),
        transactionsCopy: transactionsCopy ?? FakeSavedCopy(),
        budgetsCopy: budgetsCopy ?? FakeSavedCopy(),
        billsCopy: billsCopy ?? FakeSavedCopy(),
        goalsCopy: goalsCopy ?? FakeSavedCopy(),
        debtsCopy: debtsCopy ?? FakeSavedCopy(),
        wishesCopy: wishesCopy ?? FakeSavedCopy(),
        recentTransactionsCopy: recentCopy ?? FakeSavedCopy(),
        now: now ?? () => DateTime(2026, 12, 24, 15, 30),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls the page on show down to [finder], for rows that a long list has not
/// built yet.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// Scrolls to [finder] if needed, taps it and waits.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
