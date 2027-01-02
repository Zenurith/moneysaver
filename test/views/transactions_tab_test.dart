import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_transaction_repository.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/models/finance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_category_repository.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

/// Sends changes to a server that refuses a new type for a linked payment.
class _LinkedPayment extends FakeTransactionRepository {
  final SupabaseClient client;
  _LinkedPayment(this.client);

  @override
  Future<void> update(String id, TransactionDraft draft) =>
      SupabaseTransactionRepository(client).update(id, draft);
}

void main() {
  late FakeTransactionRepository repository;
  late FakeCategoryRepository categories;
  setUp(() {
    repository = FakeTransactionRepository();
    categories = FakeCategoryRepository();
  });

  Future<void> open(WidgetTester tester) async {
    // Tall enough to show the list below the filters.
    await openTestApp(
      tester,
      size: const Size(360, 1000),
      transactions: repository,
      categories: categories,
    );
    await tapOn(tester, find.text('Transactions'));
  }

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('adds an expense', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('Enter an amount'), findsOneWidget);
    expect(find.text('Choose a category'), findsOneWidget);

    await tester.enterText(field('amount'), '15.50');
    await tester.enterText(field('note'), 'Lunch');
    await tapOn(tester, find.text('Food').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('New transaction'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Thu, 24 Dec 2026'), findsOneWidget);
    expect(repository.stored.values.single.amount, 1550);
  });

  group('typing it in one line', () {
    bool chosen(WidgetTester tester, String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    String textOf(WidgetTester tester, String key) => tester
        .widget<EditableText>(
          find.descendant(of: field(key), matching: find.byType(EditableText)),
        )
        .controller
        .text;
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(field('typed'), text);
      await tester.pumpAndSettle();
    }

    testWidgets('fills in the form, and saves only on Save', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      await type(tester, 'lunch 12.50 yesterday');
      expect(textOf(tester, 'amount'), '12.50');
      expect(textOf(tester, 'note'), 'Lunch');
      expect(chosen(tester, 'Food'), isTrue);
      expect(chosen(tester, 'Yesterday'), isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(repository.stored, isEmpty);
      expect(tester.testTextInput.isVisible, isFalse);

      await tapOn(tester, find.text('Save'));
      final saved = repository.stored.values.single;
      expect(saved.amount, 1250);
      expect(saved.categoryId, 'food');
      expect(saved.note, 'Lunch');
      expect(saved.date, DateTime(2026, 12, 23));
    });

    testWidgets('learns from earlier notes', (tester) async {
      repository.put(testTransaction('t', categoryId: 'bills', note: 'Zumba'));
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      await type(tester, 'zumba 5');
      expect(chosen(tester, 'bills'), isTrue);
    });

    testWidgets('chooses the named account, or else the usual one', (
      tester,
    ) async {
      repository.put(testTransaction('t', moneyAccountId: 'Bank'));
      await openTestApp(
        tester,
        size: const Size(360, 1000),
        transactions: repository,
        moneyAccounts: FakeMoneyAccountRepository(repository)
          ..put('Bank')
          ..put('Cash'),
      );
      await tapOn(tester, find.text('Transactions'));
      await tapOn(tester, find.text('Add transaction'));
      expect(chosen(tester, 'Bank'), isTrue);
      await type(tester, 'lunch 12 cash');
      expect(chosen(tester, 'Cash'), isTrue);
      expect(textOf(tester, 'note'), 'Lunch');
      await type(tester, 'lunch 12');
      expect(chosen(tester, 'Bank'), isTrue);
      await tapOn(tester, find.text('No account'));
      await type(tester, 'lunch 12 cash');
      expect(chosen(tester, 'No account'), isTrue);
    });

    testWidgets('keeps what was set by hand', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      await tester.enterText(field('amount'), '9');
      await tester.enterText(field('note'), 'Mine');
      await tapOn(tester, find.widgetWithText(ChoiceChip, 'bills'));
      await tapOn(tester, find.widgetWithText(ChoiceChip, 'Yesterday'));
      await type(tester, 'gaji 12 today');
      expect(textOf(tester, 'amount'), '9');
      expect(textOf(tester, 'note'), 'Mine');
      // The category settles the type, so it stays an expense.
      expect(chosen(tester, 'bills'), isTrue);
      expect(chosen(tester, 'Yesterday'), isTrue);
      await tapOn(tester, find.text('Save'));
      expect(repository.stored.values.single.type, EntryType.expense);
    });

    testWidgets('a type chosen by hand limits the category', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      await type(tester, 'lunch 12');
      await tapOn(tester, find.text('Income').last);
      expect(chosen(tester, 'Salary'), isFalse);
      expect(find.text('Choose a category below.'), findsOneWidget);
      await type(tester, 'salary 12');
      expect(chosen(tester, 'Salary'), isTrue);
    });

    testWidgets('clearing it empties what it filled in', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      await type(tester, 'gaji 12 yesterday');
      expect(chosen(tester, 'Salary'), isTrue);
      await type(tester, '');
      expect(textOf(tester, 'amount'), '');
      expect(textOf(tester, 'note'), '');
      expect(chosen(tester, 'Food'), isFalse);
      expect(chosen(tester, 'Today'), isTrue);
    });

    testWidgets('says what is missing', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      expect(find.textContaining('Like "lunch'), findsOneWidget);
      await type(tester, 'zzz');
      expect(find.textContaining('No amount found'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('No amount found'), findsOneWidget);
      await type(tester, '2 coffee 12');
      expect(find.textContaining('More than one amount'), findsOneWidget);
      await tester.enterText(field('amount'), '12');
      await tester.pumpAndSettle();
      expect(find.textContaining('More than one amount'), findsNothing);
      expect(find.textContaining('Like "lunch'), findsOneWidget);
    });

    testWidgets('says that the amount is in another currency', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Add transaction'));
      final message = find.text(
        'This amount is in another currency. Enter the amount in MYR below.',
      );
      await type(tester, 'lunch \$12');
      expect(textOf(tester, 'amount'), '');
      expect(message, findsOneWidget);
      expect(find.textContaining('No amount found'), findsNothing);
      await type(tester, 'lunch \$12 RM50');
      expect(textOf(tester, 'amount'), '50.00');
      expect(message, findsNothing);
      await type(tester, 'lunch \$12');
      expect(message, findsOneWidget);
      await tester.enterText(field('amount'), '55');
      await tester.pumpAndSettle();
      expect(message, findsNothing);
    });

    testWidgets('is only for new transactions', (tester) async {
      repository.put(testTransaction('t', note: 'Old'));
      await open(tester);
      await tapOn(tester, find.text('-RM 15.50'));
      expect(field('typed'), findsNothing);
      await tapOn(tester, find.text('Income').last);
      expect(textOf(tester, 'amount'), '15.50');
      expect(textOf(tester, 'note'), 'Old');
    });
  });

  testWidgets('shows the most used categories first, the rest on request', (
    tester,
  ) async {
    categories.stored = [
      for (var i = 0; i < 8; i++) testCategory('c$i', 'Cat $i'),
    ];
    repository.put(testTransaction('t', categoryId: 'c7'));
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    expect(find.widgetWithText(ChoiceChip, 'Cat 7'), findsOneWidget);
    expect(find.text('Cat 4'), findsNothing);
    await tapOn(tester, find.text('More'));
    await tester.enterText(field('amount'), '5');
    await tapOn(tester, find.text('Cat 4'));
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.last.categoryId, 'c4');
  });

  testWidgets('picks yesterday or any other day', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add transaction'));
    await tester.enterText(field('amount'), '5');
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapOn(tester, find.text('Yesterday'));
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.single.date, DateTime(2026, 12, 23));

    await tapOn(tester, find.text('-RM 5.00'));
    await tapOn(tester, find.text('Other day'));
    await tapOn(tester, find.text('10'));
    await tapOn(tester, find.text('OK'));
    expect(find.text('Thu, 10 Dec 2026'), findsOneWidget);
    await tapOn(tester, find.text('Save'));
    expect(repository.stored.values.single.date, DateTime(2026, 12, 10));
  });

  testWidgets('changing the type clears the category', (tester) async {
    repository.put(testTransaction('t'));
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    expect(find.text('15.50'), findsOneWidget);
    await tapOn(tester, find.text('Income').last);
    await tapOn(tester, find.text('Save'));
    expect(find.text('Choose a category'), findsOneWidget);
    expect(repository.changes, isEmpty);
  });

  testWidgets('deletes at once, and offers to undo it', (tester) async {
    repository.put(testTransaction('t'));
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Delete transaction'));
    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsOneWidget);
    await tapOn(tester, find.text('Undo'));
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsNothing);
  });

  testWidgets('a failed delete offers no undo', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..changeError = const AppFailure('No connection');
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Delete transaction'));
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('Transaction deleted'), findsNothing);
  });

  testWidgets('a failed save keeps what was typed', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..changeError = const AppFailure('No connection');
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tester.enterText(field('amount'), '20');
    await tapOn(tester, find.text('Save'));
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
  });

  testWidgets('says why a payment keeps its type, and keeps the form', (
    tester,
  ) async {
    final client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({'code': 'MS010', 'message': 'raw'}),
          400,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    // Waiting for it would never end on the clock of a widget test.
    addTearDown(() => unawaited(client.dispose()));
    repository = _LinkedPayment(client)..put(testTransaction('t'));
    await open(tester);
    await tapOn(tester, find.text('-RM 15.50'));
    await tapOn(tester, find.text('Income').last);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Salary'));
    await tester.enterText(field('amount'), '20');
    await tester.enterText(field('note'), 'Loan');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Loan'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Salary'))
          .selected,
      isTrue,
    );
    expect(repository.stored['t']!.type, EntryType.expense);
    expect(find.textContaining('payment'), findsOneWidget);
  });

  testWidgets('filters by month, text, type and category', (tester) async {
    repository
      ..put(testTransaction('a', note: 'Lunch'))
      ..put(
        testTransaction(
          'b',
          type: EntryType.income,
          categoryId: 'salary',
          amount: 300000,
        ),
      )
      ..put(testTransaction('c', amount: 700, date: DateTime(2026, 11, 3)));
    await open(tester);
    expect(find.text('+RM 3,000.00'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);

    await tapOn(tester, find.byTooltip('Previous month'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsOneWidget);

    await tapOn(tester, find.text('All time'));
    expect(find.text('-RM 7.00'), findsOneWidget);
    expect(find.text('-RM 15.50'), findsOneWidget);

    await tapOn(tester, find.text('Income'));
    expect(find.text('-RM 15.50'), findsNothing);
    await tapOn(tester, find.text('All'));

    await tapOn(tester, find.text('All categories'));
    await tapOn(tester, find.text('Salary (income)').last);
    expect(find.text('+RM 3,000.00'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);
    await tapOn(tester, find.text('Expenses'));
    expect(find.text('All categories'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'lun');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('-RM 15.50'), findsOneWidget);
    expect(find.text('-RM 7.00'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    repository
      ..put(testTransaction('t'))
      ..loadError = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    repository.loadError = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('-RM 15.50'), findsOneWidget);
  });

  testWidgets('fits a small phone with long text', (tester) async {
    repository.put(
      testTransaction('t', amount: 100000000000, note: 'Long note ' * 40),
    );
    await openTestApp(
      tester,
      size: const Size(320, 568),
      transactions: repository,
      categories: categories,
    );
    await tapOn(tester, find.text('Transactions'));
    expect(tester.takeException(), isNull);
    await tapOn(tester, find.text('Add transaction'));
    expect(tester.takeException(), isNull);
  });
}
