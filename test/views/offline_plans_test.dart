import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/debts/model/debt.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_bill_repository.dart';
import '../support/fake_debt_repository.dart';
import '../support/fake_device.dart';
import '../support/fake_reminder_repository.dart';
import '../support/fake_savings_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/fake_wishlist_repository.dart';
import '../support/test_app.dart';

const _down = OfflineFailure();
const _updated = 'Updated yesterday, 2:20 PM';

class _CountedSavings extends FakeSavingsRepository {
  int loads = 0;
  @override
  Future<List<SavingsGoal>> loadGoals() {
    loads++;
    return super.loadGoals();
  }
}

/// Bills, savings, debts and the wishlist as they were loaded last.
void main() {
  final day = DateTime(2026, 12, 10), at = DateTime(2026, 12, 23, 14, 20);
  late FakeAuthRepository auth;
  late FakeBillRepository bills;
  late _CountedSavings savings;
  late FakeDebtRepository debts;
  late FakeWishlistRepository wishlist;
  late FakeReminderRepository reminders;
  setUp(() {
    final transactions = FakeTransactionRepository();
    auth = FakeAuthRepository()..saved = testAccount;
    bills = FakeBillRepository(transactions)..put('Rent');
    savings = _CountedSavings()..put('Trip');
    debts = FakeDebtRepository(bills)..put('Car', billId: 'Rent');
    wishlist = FakeWishlistRepository(transactions, savings)..put('Chair');
    reminders = FakeReminderRepository()
      ..settings = const ReminderSettings(enabled: true);
  });

  void disconnect() {
    auth
      ..onDevice = testAccount
      ..error = _down;
    bills.loadError = savings.loadError = _down;
    debts.loadError = wishlist.loadError = _down;
  }

  Future<void> reconnect(WidgetTester tester) async {
    auth.error = null;
    bills.loadError = savings.loadError = null;
    debts.loadError = wishlist.loadError = null;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
  }

  FakeSavedCopy<Loaded<List<T>>> keep<T>(List<T> items) => FakeSavedCopy()
    ..owner = testAccount.id
    ..value = Loaded(items, at);

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 2000)}) =>
      openTestApp(
        tester,
        size: size,
        auth: auth,
        transactions: bills.transactions,
        bills: bills,
        savings: savings,
        debts: debts,
        wishlist: wishlist,
        reminders: reminders,
        billsCopy: keep([
          Bill(
            id: 'Rent',
            name: 'Old rent',
            categoryId: 'bills',
            amount: 7700,
            repeat: BillRepeat.monthly,
            dueDate: DateTime(2026, 12, 26),
          ),
        ]),
        goalsCopy: keep(const [
          SavingsGoal(id: 'Trip', name: 'Old trip', target: 9900, saved: 100),
          SavingsGoal(
            id: 'Chair',
            name: 'Chair goal',
            target: 5,
            saved: 1,
            wishId: 'Chair',
          ),
        ]),
        debtsCopy: keep([
          Debt(
            id: 'Car',
            name: 'Old car',
            kind: DebtKind.instalments,
            owed: 8800,
            enteredOwed: 8800,
            enteredAt: day,
            enteredOn: day,
            startedOwed: 9000,
            rate: 0,
            monthlyPayment: 7700,
            billId: 'Rent',
          ),
        ]),
        wishesCopy: keep([
          Wish(
            id: 'Chair',
            name: 'Old chair',
            price: 6600,
            kind: WishKind.want,
            addedOn: day,
            waitDays: 7,
          ),
          Wish(
            id: 'Bag',
            name: 'Old bag',
            price: 100,
            kind: WishKind.want,
            addedOn: DateTime(2026, 11),
            waitDays: 7,
            status: WishStatus.bought,
            boughtOn: DateTime(2026, 11, 20),
          ),
        ]),
      );

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  void none(List<String> labels) {
    for (final label in labels) {
      expect(find.text(label), findsNothing, reason: label);
      expect(find.byTooltip(label), findsNothing, reason: label);
    }
  }

  testWidgets('can be seen but not changed', (tester) async {
    disconnect();
    await open(tester);
    expect(find.textContaining(_updated), findsNWidgets(4));

    await tapOn(tester, find.text('Bills'));
    expect(find.text(_updated), findsOneWidget);
    none(['Add bill']);
    await tapOn(tester, find.text('Old rent'));
    expect(find.text('RM 77.00'), findsOneWidget);
    expect(find.text(_updated), findsOneWidget);
    none(['Mark as paid', 'Edit bill']);
    await back(tester);
    await back(tester);

    await tapOn(tester, find.text('Savings goals'));
    expect(find.text(_updated), findsOneWidget);
    none(['Add goal']);
    await tapOn(tester, find.text('Old trip'));
    expect(find.text(_updated), findsOneWidget);
    none(['Add money', 'Take money out', 'Edit goal']);
    await back(tester);
    await back(tester);

    await tapOn(tester, find.text('Debts'));
    expect(find.text(_updated), findsOneWidget);
    none(['Add debt']);
    await tapOn(tester, find.text('Old car'));
    expect(find.text('RM 88.00'), findsOneWidget);
    expect(find.text('Old rent'), findsOneWidget);
    none(['Record payment', 'Update balance', 'Edit debt']);
    await back(tester);
    await back(tester);

    await tapOn(tester, find.text('Wishlist'));
    expect(find.text(_updated), findsOneWidget);
    expect(find.text('Was it worth it?'), findsOneWidget);
    none(['Add item', 'Yes', 'No']);
    await tapOn(tester, find.text('Old chair'));
    expect(find.text('Saving for this'), findsOneWidget);
    none(['Skip it', 'Buy it', 'Delete item', 'Edit item', 'Talk it through']);
    await reconnect(tester);
    expect(find.text('Skip it'), findsOneWidget);
    expect(find.textContaining('Updated'), findsNothing);
    await back(tester);
    expect(find.text('Add item'), findsOneWidget);
  });

  testWidgets('never changes reminders', (tester) async {
    disconnect();
    await open(tester);
    expect(find.textContaining(_updated), findsNWidgets(4));
    expect(reminders.schedules, isEmpty);
    await reconnect(tester);
    expect(reminders.schedules, isNotEmpty);
    for (final schedule in reminders.schedules) {
      for (final reminder in schedule) {
        expect(reminder.title, isNot(contains('Old')));
      }
    }
  });

  testWidgets('keeps bill reminders when only the wishlist is old', (
    tester,
  ) async {
    wishlist.loadError = const AppFailure('No wishlist');
    await open(tester);
    expect(reminders.titles, contains('Rent is due today'));
    expect(reminders.titles.join(), isNot(contains('Old')));
  });

  testWidgets('is never compared with debts and goals that loaded', (
    tester,
  ) async {
    savings.wishIds['Trip'] = 'Gone';
    bills.loadError = wishlist.loadError = const AppFailure('Not now');
    await open(tester);
    expect(find.textContaining(_updated), findsNWidgets(2));
    expect((debts.loads, savings.loads), (1, 1));
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    disconnect();
    await open(tester, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    for (final (card, item) in [
      ('Bills', 'Old rent'),
      ('Savings goals', 'Old trip'),
      ('Debts', 'Old car'),
      ('Wishlist', 'Old chair'),
    ]) {
      await scrollTo(tester, find.text(card));
      await tapOn(tester, find.text(card));
      await scrollTo(tester, find.textContaining(item));
      await tapOn(tester, find.textContaining(item));
      expect(tester.takeException(), isNull, reason: card);
      await back(tester);
      await back(tester);
    }
  });
}
