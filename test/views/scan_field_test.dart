import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/features/auth/model/account.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_device.dart';
import '../support/fake_money_account_repository.dart';
import '../support/fake_picture_reader.dart';
import '../support/fake_transaction_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository repository;
  late FakeMoneyAccountRepository accounts;
  late FakePictureReader pictures;
  setUp(() {
    repository = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(repository);
    pictures = FakePictureReader();
  });

  Finder field(String key) => find.byKey(ValueKey(key));
  String textOf(WidgetTester tester, String key) => tester
      .widget<EditableText>(
        find.descendant(of: field(key), matching: find.byType(EditableText)),
      )
      .controller
      .text;
  bool chosen(WidgetTester tester, String label) => tester
      .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
      .selected;

  Future<void> open(WidgetTester tester, {Size? size}) async {
    await openTestApp(
      tester,
      size: size ?? const Size(360, 1200),
      transactions: repository,
      moneyAccounts: accounts,
      pictures: pictures,
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
  }

  Future<void> scan(
    WidgetTester tester,
    List<String>? rows, {
    bool camera = false,
  }) async {
    pictures.rows = rows;
    await tapOn(tester, find.text('Scan a receipt'));
    await tapOn(
      tester,
      find.text(camera ? 'Take a photo' : 'Choose a picture'),
    );
  }

  const receipt = [
    'KEDAI CONTOH',
    'Date | 23/12/2026',
    'Item | Amount',
    'Roti | 4.50',
    'Susu | 8.00',
    'Total | 12.50',
  ];
  const payment = [
    '-RM12.00 | +12 points',
    'Transaction Type | Payment',
    'Merchant | KEDAI CONTOH',
    'Payment Method | eWallet Balance',
    'Date/Time | 23/12/2026 14:30:05',
    'Wallet Ref | 202612230000000001',
  ];

  testWidgets('fills in the form from a photo, and saves only on Save', (
    tester,
  ) async {
    repository.put(testTransaction('old', note: 'Kedai Contoh', amount: 100));
    await open(tester);
    await scan(tester, receipt, camera: true);
    expect(pictures.cameras, [true]);
    expect(textOf(tester, 'amount'), '12.50');
    expect(textOf(tester, 'note'), 'KEDAI CONTOH\nRoti 4.50\nSusu 8.00');
    expect(chosen(tester, 'Yesterday'), isTrue);
    expect(chosen(tester, 'Food'), isTrue);
    expect(repository.stored, hasLength(1));

    await tapOn(tester, find.text('Save'));
    final saved = repository.stored.values.last;
    expect(saved.amount, 1250);
    expect(saved.date, DateTime(2026, 12, 23));
    expect(saved.note, 'KEDAI CONTOH\nRoti 4.50\nSusu 8.00');
  });

  testWidgets('chooses the Touch \'n Go account for its payment', (
    tester,
  ) async {
    for (final (id, name) in [('bank', 'Bank'), ('tng', "Touch 'n Go")]) {
      await accounts.addAccount(
        id,
        MoneyAccountDraft(
          name: name,
          kind: MoneyAccountKind.ewallet,
          opening: 10000,
        ),
      );
    }
    await open(tester);
    await scan(tester, payment);
    expect(pictures.cameras, [false]);
    expect(textOf(tester, 'amount'), '12.00');
    expect(textOf(tester, 'note'), 'KEDAI CONTOH');
    expect(chosen(tester, "Touch 'n Go"), isTrue);
  });

  testWidgets('chooses a remembered account without a connection', (
    tester,
  ) async {
    accounts.loadError = const OfflineFailure();
    await openTestApp(
      tester,
      size: const Size(360, 1200),
      transactions: repository,
      moneyAccounts: accounts,
      pictures: pictures,
      moneyAccountsCopy: FakeSavedCopy<Loaded<List<MoneyAccount>>>()
        ..owner = testAccount.id
        ..value = Loaded([
          for (final (id, name) in [('bank', 'Bank'), ('tng', "Touch 'n Go")])
            MoneyAccount(
              id: id,
              name: name,
              kind: MoneyAccountKind.ewallet,
              opening: 0,
              balance: 0,
            ),
        ], DateTime(2026, 12, 23, 9, 5)),
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
    await scan(tester, payment);
    expect(textOf(tester, 'amount'), '12.00');
    expect(chosen(tester, "Touch 'n Go"), isTrue);
  });

  testWidgets('keeps what the user set, and replaces the last scan', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(field('note'), 'Mine');
    await scan(tester, receipt);
    expect(textOf(tester, 'note'), 'Mine');
    expect(textOf(tester, 'amount'), '12.50');

    await scan(tester, payment);
    expect(textOf(tester, 'note'), 'Mine');
    expect(textOf(tester, 'amount'), '12.00');

    // Going back keeps the last one.
    await scan(tester, null);
    expect(textOf(tester, 'amount'), '12.00');

    // The typed line says more about the amount, and nothing about the day.
    await tester.enterText(field('typed'), 'lunch 9');
    await tester.pumpAndSettle();
    expect(textOf(tester, 'amount'), '9.00');
    expect(chosen(tester, 'Yesterday'), isTrue);
    await tester.enterText(field('typed'), '');
    await tester.pumpAndSettle();
    expect(textOf(tester, 'amount'), '12.00');
  });

  testWidgets('offers unclear amounts with none chosen', (tester) async {
    await open(tester);
    await scan(tester, ['Total | 9.00', 'Total | 12.00']);
    expect(textOf(tester, 'amount'), '');
    expect(find.textContaining('The amount is not clear'), findsOneWidget);
    expect(chosen(tester, 'RM 12.00'), isFalse);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'RM 12.00'));
    expect(textOf(tester, 'amount'), '12.00');
    expect(chosen(tester, 'RM 12.00'), isTrue);
    expect(find.textContaining('The amount is not clear'), findsNothing);

    // It came from the scan, so the next one replaces it.
    await scan(tester, receipt);
    expect(textOf(tester, 'amount'), '12.50');
    // An amount entered by hand stays.
    await tester.enterText(field('amount'), '7');
    await scan(tester, payment);
    expect(textOf(tester, 'amount'), '7');
  });

  testWidgets('a chosen amount stays while typing a line', (tester) async {
    await open(tester);
    await scan(tester, ['Total | 9.00', 'Total | 12.00']);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'RM 12.00'));
    await tester.enterText(field('typed'), 'lunch');
    await tester.pumpAndSettle();
    expect(textOf(tester, 'amount'), '12.00');
    expect(textOf(tester, 'note'), 'Lunch');
  });

  testWidgets('shows the currency of the account', (tester) async {
    repository.put(
      testTransaction('old', amount: 1200, date: DateTime(2026, 12, 24)),
    );
    await openTestApp(
      tester,
      size: const Size(360, 1200),
      auth: FakeAuthRepository()
        ..saved = const Account(
          id: 'user-1',
          name: 'Aina',
          email: 'aina@example.com',
          currency: 'SGD',
        ),
      transactions: repository,
      pictures: pictures,
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
    await scan(tester, ['Total | 9.00', 'Total | 12.00']);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'SGD 12.00'));
    expect(find.textContaining('You already have SGD 12.00'), findsOneWidget);
    // Touch 'n Go always pays in ringgit.
    await scan(tester, ['RM 9.00', 'RM 4.00', ...payment.skip(1)]);
    expect(find.widgetWithText(ChoiceChip, 'RM 9.00'), findsOneWidget);
  });

  testWidgets('never fills in ringgit for an account in another currency', (
    tester,
  ) async {
    await openTestApp(
      tester,
      size: const Size(360, 1200),
      auth: FakeAuthRepository()
        ..saved = const Account(
          id: 'user-1',
          name: 'Aina',
          email: 'aina@example.com',
          currency: 'SGD',
        ),
      transactions: repository,
      pictures: pictures,
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
    await scan(tester, payment);
    expect(textOf(tester, 'note'), 'KEDAI CONTOH');
    expect(textOf(tester, 'amount'), '');
    const message =
        'You paid RM 12.00, which is in ringgit. Enter the amount in SGD '
        'below.';
    expect(find.text(message), findsOneWidget);
    await tester.enterText(field('amount'), '3.70');
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
  });

  testWidgets('a ringgit choice is no amount in another currency', (
    tester,
  ) async {
    await openTestApp(
      tester,
      size: const Size(360, 1200),
      auth: FakeAuthRepository()
        ..saved = const Account(
          id: 'user-1',
          name: 'Aina',
          email: 'aina@example.com',
          currency: 'SGD',
        ),
      transactions: repository,
      pictures: pictures,
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
    await scan(tester, ['RM 9.00', 'RM 4.00', ...payment.skip(1)]);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'RM 9.00'));
    expect(textOf(tester, 'amount'), '');
    expect(
      find.text('This payment is in ringgit. Enter the amount in SGD below.'),
      findsOneWidget,
    );
    // The same figure in Singapore dollars is not that choice.
    await tester.enterText(field('amount'), '9.00');
    await tester.pumpAndSettle();
    expect(chosen(tester, 'RM 9.00'), isFalse);
  });

  testWidgets('says what is missing, or does not add up', (tester) async {
    await open(tester);
    await scan(tester, ['KEDAI CONTOH']);
    expect(find.text('No amount found. Enter it below.'), findsOneWidget);
    expect(find.text('No date found. Check the day below.'), findsOneWidget);
    await scan(tester, ['Item | Amount', 'Roti | 4.50', 'Total | 12.50']);
    expect(find.textContaining('do not add up'), findsOneWidget);
  });

  testWidgets('fills in nothing for money received and reloads', (
    tester,
  ) async {
    await open(tester);
    await scan(tester, payment);
    await scan(tester, ['+RM 5.00', ...payment.skip(2)]);
    expect(find.textContaining('looks like money received'), findsOneWidget);
    expect(textOf(tester, 'amount'), '');
    expect(textOf(tester, 'note'), '');
    await scan(tester, [
      'RM 50.00',
      'Transaction Type | Reload',
      ...payment.skip(3),
    ]);
    expect(find.textContaining('looks like a reload'), findsOneWidget);
    expect(textOf(tester, 'amount'), '');
  });

  testWidgets('warns about the same payment, which can still be saved', (
    tester,
  ) async {
    repository.put(
      testTransaction('old', amount: 1200, date: DateTime(2026, 12, 23)),
    );
    await open(tester);
    await scan(tester, payment);
    expect(find.textContaining('You already have RM 12.00'), findsOneWidget);
    await tapOn(tester, find.text('Today'));
    expect(find.textContaining('You already have'), findsNothing);
    await tapOn(tester, find.text('Yesterday'));
    expect(find.textContaining('You already have'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapOn(tester, find.text('Save'));
    expect(repository.stored, hasLength(2));
  });

  testWidgets('shows why it failed, and works on a small phone', (
    tester,
  ) async {
    pictures.error = const AppFailure('The camera could not be opened.');
    await open(tester, size: const Size(320, 480));
    await scan(tester, null, camera: true);
    expect(find.text('The camera could not be opened.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('is only for new transactions', (tester) async {
    repository.put(testTransaction('t', note: 'Old'));
    await openTestApp(
      tester,
      size: const Size(360, 1000),
      transactions: repository,
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Old'));
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(find.text('Scan a receipt'), findsNothing);
  });
}
