import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_transaction_repository.dart';
import '../support/fake_wishlist_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeWishlistRepository wishlist;
  setUp(() {
    transactions = FakeTransactionRepository();
    wishlist = FakeWishlistRepository(transactions);
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1000),
  }) => openTestApp(
    tester,
    size: size,
    transactions: transactions,
    wishlist: wishlist,
  );
  Future<void> open(WidgetTester tester) async {
    await start(tester);
    await tapOn(tester, find.text('Wishlist'));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds an item, which has to wait, and edits it', (tester) async {
    await open(tester);
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
    await tapOn(tester, find.text('Add item'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter a name'), findsOneWidget);
    await tester.enterText(field('wish name'), 'Headphones');
    await tester.enterText(field('wish price'), '899');
    await tester.enterText(field('wish reason'), 'Old ones broke');
    await tapOn(tester, find.text('Need'));
    await tapOn(tester, find.text('3 days'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Still waiting'), findsOneWidget);
    expect(
      find.text('RM 899.00 · Need · until Sun, 27 Dec 2026'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('Headphones'));
    expect(find.text('Old ones broke'), findsOneWidget);
    expect(find.text('Buy it'), findsNothing);
    expect(find.text('Skip it'), findsNothing);
    await tapOn(tester, find.byTooltip('Edit item'));
    await tapOn(tester, find.text('30 days'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Decide from Sat, 23 Jan 2027'), findsOneWidget);
  });

  testWidgets('skipping adds to the money not spent', (tester) async {
    wishlist.put('Chair', price: 120000);
    await start(tester);
    expect(find.text('1 ready to decide'), findsOneWidget);
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Chair'));
    wishlist.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Skip'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    wishlist.changeError = null;
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Skip'));
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.byTooltip('Edit item'), findsNothing);
    await back(tester);
    expect(find.text('Money you didn’t spend'), findsOneWidget);
    expect(find.text('RM 1,200.00'), findsOneWidget);
    await back(tester);
    expect(find.text('RM 1,200.00 you didn’t spend'), findsOneWidget);
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });

  testWidgets('buying adds a transaction, kept when the item is deleted', (
    tester,
  ) async {
    wishlist.put('Chair');
    await open(tester);
    await tapOn(tester, find.text('Chair'));
    await tapOn(tester, find.text('Buy it'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(find.text('Choose a category'), findsOneWidget);
    await tester.enterText(field('paid amount'), '80');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(find.text('Bought'), findsOneWidget);
    await tapOn(tester, find.text('Delete item'));
    await tapOn(tester, find.text('Delete'));
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
    await back(tester);
    await scrollTo(tester, find.text('-RM 80.00'));
    expect(find.text('-RM 80.00'), findsOneWidget);
  });

  testWidgets('opening after a load failure tries again', (tester) async {
    wishlist.loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    wishlist.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Nothing on your wishlist'), findsOneWidget);
  });

  testWidgets('fits a small phone with large amounts', (tester) async {
    const name = 'A very long item name that does not fit on one line at all';
    wishlist.put(name, price: 100000000000, reason: 'long words ' * 18);
    await start(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text(name));
    await scrollTo(tester, find.text('Buy it'));
    await tapOn(tester, find.text('Buy it'));
    expect(tester.takeException(), isNull);
  });
}
