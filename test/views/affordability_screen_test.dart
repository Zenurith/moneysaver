import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/advice/model/advice_repository.dart';

import '../support/fake_advice_repository.dart';
import '../support/fake_auth_repository.dart';
import '../support/fake_report_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeReportRepository reports;
  late FakeAdviceRepository advice;
  late FakeAdviceConsentRepository consent;
  setUp(() {
    transactions = FakeTransactionRepository()
      ..put(testTransaction('t', amount: 120000, date: DateTime(2026, 11, 5)));
    reports = FakeReportRepository(transactions);
    advice = FakeAdviceRepository();
    consent = FakeAdviceConsentRepository();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 640),
  }) async {
    await openTestApp(
      tester,
      size: size,
      transactions: transactions,
      reports: reports,
      advice: advice,
      consent: consent,
    );
    await scrollTo(tester, find.text('Can I afford it?'));
    await tapOn(tester, find.text('Can I afford it?'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));
  Future<void> enter(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(field(key));
    await tester.enterText(field(key), text);
    // Typing scrolls to the field.
    await tester.pumpAndSettle();
  }

  testWidgets('fills in the average and shows the result', (tester) async {
    await open(tester);
    expect(find.text('1200.00'), findsOneWidget);
    await enter(tester, 'instalment', '800');
    await enter(tester, 'income', '6000');
    await enter(tester, 'repayments', '1800');
    await tapOn(tester, find.text('Check'));
    expect(find.text('Moderate risk'), findsOneWidget);
    expect(find.text('30.0%'), findsOneWidget);
    expect(find.text('43.3%'), findsOneWidget);
    expect(find.text('RM 3,000.00'), findsOneWidget);
    expect(find.text('RM 2,200.00'), findsOneWidget);
    expect(find.textContaining('DTI'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await enter(tester, 'instalment', '3500');
    await tapOn(tester, find.text('Check'));
    expect(find.text('High risk'), findsOneWidget);
    expect(
      find.text('You would be RM 500.00 short each month.'),
      findsOneWidget,
    );
  });

  testWidgets('goes to the first missing amount', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Check'));
    expect(find.text('Your result'), findsNothing);
    expect(find.text('Enter an amount above zero'), findsNWidgets(2));
    expect(field('instalment').hitTestable(), findsOneWidget);
  });

  testWidgets('works when the averages cannot be loaded', (tester) async {
    reports.error = const AppFailure('No connection');
    await open(tester);
    expect(find.textContaining('No connection'), findsOneWidget);
    await enter(tester, 'instalment', '500');
    await enter(tester, 'loan', '12000');
    await enter(tester, 'income', '5000');
    await enter(tester, 'living costs', '0');
    await tapOn(tester, find.text('Check'));
    expect(find.text('Low risk'), findsOneWidget);
    expect(find.text('20.0%'), findsOneWidget);
  });

  Future<void> openResult(WidgetTester tester) async {
    await open(tester);
    await enter(tester, 'instalment', '500');
    await enter(tester, 'income', '5000');
    await tapOn(tester, find.text('Check'));
    await scrollTo(tester, find.text('What does this mean?'));
  }

  testWidgets('sends nothing until the user agrees, and asks once', (
    tester,
  ) async {
    await openResult(tester);
    await tapOn(tester, find.text('What does this mean?'));
    expect(find.textContaining('no amounts, no name'), findsOneWidget);
    await tapOn(tester, find.text('Cancel'));
    expect(advice.asked, isEmpty);

    await tapOn(tester, find.text('What does this mean?'));
    await tapOn(tester, find.text('Agree'));
    expect(advice.asked, [AdviceQuestion.meaning]);
    expect(find.text('Advice on meaning'), findsOneWidget);
    expect(find.textContaining('Written by AI'), findsOneWidget);
    expect(consent.agreed, {testAccount.id});

    await tapOn(tester, find.text('How can I lower my risk?'));
    expect(find.text('Agree'), findsNothing);
    expect(find.text('Advice on lowerRisk'), findsOneWidget);
  });

  testWidgets('keeps the result when advice fails', (tester) async {
    consent.agreed.add(testAccount.id);
    advice.error = const AppFailure('Not available');
    await openResult(tester);
    await tapOn(tester, find.text('What does this mean?'));
    expect(find.text('Not available'), findsOneWidget);
    await scrollTo(tester, find.text('What does this mean?'));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('Low risk'), findsOneWidget);
  });

  testWidgets('fits a wide window', (tester) async {
    await open(tester, size: const Size(1200, 800));
    await enter(tester, 'instalment', '500');
    await enter(tester, 'income', '5000');
    await tapOn(tester, find.text('Check'));
    expect(find.text('Low risk'), findsOneWidget);
  });
}
