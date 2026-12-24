import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/presentation/app_presenters.dart';
import 'package:pratical/main.dart';

import 'fake_auth_repository.dart';
import 'fake_budget_repository.dart';
import 'fake_category_repository.dart';
import 'fake_overview_repository.dart';
import 'fake_report_repository.dart';
import 'fake_savings_repository.dart';
import 'fake_transaction_repository.dart';

/// Opens the whole app with fakes, on 24 December 2026.
Future<void> openTestApp(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  FakeAuthRepository? auth,
  FakeCategoryRepository? categories,
  FakeTransactionRepository? transactions,
  FakeOverviewRepository? overview,
  FakeBudgetRepository? budgets,
  FakeReportRepository? reports,
  FakeSavingsRepository? savings,
}) async {
  final stored = transactions ?? FakeTransactionRepository();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MoneySaverApp(
      presenters: AppPresenters(
        authRepository: auth ?? (FakeAuthRepository()..saved = testAccount),
        categoryRepository: categories ?? FakeCategoryRepository(),
        transactionRepository: stored,
        overviewRepository: overview ?? FakeOverviewRepository(stored),
        budgetRepository: budgets ?? FakeBudgetRepository(stored),
        reportRepository: reports ?? FakeReportRepository(stored),
        savingsRepository: savings ?? FakeSavingsRepository(),
        now: () => DateTime(2026, 12, 24, 15, 30),
      ),
    ),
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
