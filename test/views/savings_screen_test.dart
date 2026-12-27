import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_savings_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeSavingsRepository savings;
  setUp(() => savings = FakeSavingsRepository());

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 900),
  }) async {
    await openTestApp(tester, size: size, savings: savings);
    await scrollTo(tester, find.text('Savings goals'));
    await tapOn(tester, find.text('Savings goals'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds a goal and saves towards it', (tester) async {
    await open(tester);
    expect(find.text('No savings goals yet'), findsOneWidget);
    await tapOn(tester, find.text('Add goal'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a name'), findsOneWidget);
    await tester.enterText(field('goal name'), 'Laptop');
    await tester.enterText(field('target'), '3000');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 0.00 of RM 3,000.00'), findsOneWidget);

    await tapOn(tester, find.text('Laptop'));
    expect(find.text('Nothing added yet.'), findsOneWidget);
    await tapOn(tester, find.text('Add money'));
    await tester.enterText(field('entry amount'), '500');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 500.00 of RM 3,000.00'), findsOneWidget);
    expect(find.text('+RM 500.00'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('RM 500.00 saved in 1 goal'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });

  testWidgets('cannot take out more than is saved', (tester) async {
    savings.put('Trip', saved: 5000);
    await open(tester);
    await tapOn(tester, find.text('Trip'));
    await tapOn(tester, find.text('Take money out'));
    expect(find.text('RM 50.00 saved'), findsOneWidget);
    await tester.enterText(field('entry amount'), '51');
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('more than you have saved'), findsOneWidget);
    await tester.enterText(field('entry amount'), '50');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 0.00 of RM 1,000.00'), findsOneWidget);
    expect(find.text('-RM 50.00'), findsOneWidget);
  });

  testWidgets('celebrates once when a goal is reached', (tester) async {
    savings.put('Trip', target: 10000, saved: 5000);
    await open(tester);
    await tapOn(tester, find.text('Trip'));
    await tapOn(tester, find.text('Add money'));
    await tester.enterText(field('entry amount'), '50');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 100.00'), findsOneWidget);
    expect(find.text('saved for Trip'), findsOneWidget);
    await tapOn(tester, find.text('Done'));
    expect(find.text('RM 100.00 of RM 100.00'), findsOneWidget);

    await tapOn(tester, find.text('Add money'));
    await tester.enterText(field('entry amount'), '1');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('shows a plan, a late goal and a finished one', (tester) async {
    savings
      ..put('Plan', target: 10000, date: DateTime(2027, 1, 31))
      ..put('Late', date: DateTime(2026, 11, 30))
      ..put('Done', target: 5000, saved: 5000);
    await open(tester);
    expect(
      find.text('Save RM 50.00 a month to finish by Sun, 31 Jan 2027'),
      findsOneWidget,
    );
    expect(find.text('Was due Mon, 30 Nov 2026'), findsOneWidget);
    expect(find.text('Goal reached'), findsOneWidget);
  });

  testWidgets('deletes an entry, then the goal', (tester) async {
    savings.put('Trip', saved: 5000);
    await open(tester);
    await tapOn(tester, find.text('Trip'));
    await tapOn(tester, find.byTooltip('Delete entry'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('Nothing added yet.'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Edit goal'));
    await tapOn(tester, find.text('Delete goal'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No savings goals yet'), findsOneWidget);
  });

  testWidgets('says why an entry could not be deleted', (tester) async {
    savings.put('Trip', saved: 5000);
    await open(tester);
    await tapOn(tester, find.text('Trip'));
    savings.changeError = const AppFailure('No connection');
    await tapOn(tester, find.byTooltip('Delete entry'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    expect(find.text('+RM 50.00'), findsOneWidget);
  });

  testWidgets('a target date can be set and removed', (tester) async {
    savings.put('Trip', date: DateTime(2027, 1, 31));
    await open(tester);
    await tapOn(tester, find.text('Trip'));
    await tapOn(tester, find.byTooltip('Edit goal'));
    await tapOn(tester, find.byTooltip('Remove date'));
    expect(find.text('Target date (optional)'), findsOneWidget);
    await tapOn(tester, find.text('Save'));
    expect(savings.goals['Trip']!.targetDate, isNull);
    await tapOn(tester, find.byTooltip('Edit goal'));
    await tapOn(tester, find.text('Target date (optional)'));
    await tapOn(tester, find.text('OK'));
    await tapOn(tester, find.text('Save'));
    expect(savings.goals['Trip']!.targetDate, DateTime(2026, 12, 24));
  });

  testWidgets('opening after a load failure tries again', (tester) async {
    savings.loadError = const AppFailure('No connection');
    await openTestApp(tester, size: const Size(360, 900), savings: savings);
    expect(find.textContaining('Could not load'), findsOneWidget);
    await tapOn(tester, find.text('Savings goals'));
    expect(find.text('No connection'), findsOneWidget);
    savings.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('No savings goals yet'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    savings.put(
      'A very long goal name that does not fit on one line',
      target: 100000000000,
      saved: 99999999999,
      date: DateTime(2027),
    );
    await open(tester, size: const Size(320, 568));
    await tapOn(tester, find.textContaining('A very long'));
    await tapOn(tester, find.text('Take money out'));
    expect(tester.takeException(), isNull);
  });
}
