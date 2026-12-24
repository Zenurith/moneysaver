import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/models/finance.dart';
import 'package:pratical/widgets/income_spending_chart.dart';

import '../support/fake_report_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeReportRepository reports;
  setUp(() {
    transactions = FakeTransactionRepository()
      ..put(testTransaction('dec', amount: 9900))
      ..put(testTransaction('nov', amount: 6000, date: DateTime(2026, 11, 5)))
      ..put(testTransaction('oct', amount: 2000, date: DateTime(2026, 10, 5)))
      ..put(
        testTransaction(
          'pay',
          type: EntryType.income,
          categoryId: 'salary',
          amount: 50000,
          date: DateTime(2026, 11, 1),
        ),
      );
    reports = FakeReportRepository(transactions);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 1800),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      reports: reports,
    );
    await tapOn(tester, find.text('Reports'));
  }

  testWidgets('shows totals, average, months and categories', (tester) async {
    await open(tester);
    expect(find.text('RM 321.00'), findsOneWidget);
    // October and November only: December is not finished.
    expect(find.text('RM 40.00'), findsOneWidget);
    expect(find.text('Based on 2 full months'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('RM 440.00'), findsOneWidget);
    expect(find.text('Nothing recorded'), findsNWidgets(3));
    expect(find.text('RM 179.00'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('tapping a month in the chart shows its amounts', (tester) async {
    await open(tester);
    await tester.tap(find.text('Nov'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text('November 2026\nIncome RM 500.00\nSpending RM 60.00'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('axis labels are not cut off', (tester) async {
    await open(tester);
    final chart = find.byType(IncomeSpendingChart);
    final plot = find.descendant(of: chart, matching: find.byType(Stack)).first;
    // The largest amount is RM 500, so the axis runs from 0 to 600 by 200s.
    for (final label in ['0', '200', '400', '600']) {
      final text = tester.getRect(
        find.descendant(of: chart, matching: find.text(label)),
      );
      expect(text.top, greaterThanOrEqualTo(tester.getRect(plot).top));
      expect(text.bottom, lessThanOrEqualTo(tester.getRect(plot).bottom));
    }
  });

  testWidgets('switches to twelve months', (tester) async {
    await open(tester);
    expect(find.text('January 2026'), findsNothing);
    await tapOn(tester, find.text('12 months'));
    expect(find.text('January 2026'), findsOneWidget);
  });

  testWidgets('updates after a transaction changes', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Overview'));
    await tapOn(tester, find.text('-RM 99.00'));
    await tapOn(tester, find.text('Delete transaction'));
    await tapOn(tester, find.widgetWithText(TextButton, 'Delete'));
    await tapOn(tester, find.text('Reports'));
    expect(find.text('RM 420.00'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    reports.error = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    reports.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Month by month'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    transactions.put(
      testTransaction('big', amount: 100000000000, date: DateTime(2026, 9)),
    );
    await open(tester, size: const Size(320, 568));
    await tapOn(tester, find.text('12 months'));
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
