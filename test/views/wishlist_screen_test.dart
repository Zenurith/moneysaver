import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';
import 'package:pratical/features/wishlist/model/wish.dart';
import 'package:pratical/models/finance.dart';

import '../support/fake_advice_repository.dart';
import '../support/fake_bill_repository.dart';
import '../support/fake_budget_repository.dart';
import '../support/fake_overview_repository.dart';
import '../support/fake_reminder_repository.dart';
import '../support/fake_savings_repository.dart';
import '../support/fake_transaction_repository.dart';
import '../support/fake_wishlist_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeWishlistRepository wishlist;
  late FakeOverviewRepository overview;
  late FakeBudgetRepository budgets;
  late FakeBillRepository bills;
  late FakeReminderRepository reminders;
  late FakeSavingsRepository savings;
  late FakeWishChatRepository chat;
  late FakeAdviceConsentRepository chatConsent;
  setUp(() {
    chat = FakeWishChatRepository();
    chatConsent = FakeAdviceConsentRepository();
    transactions = FakeTransactionRepository();
    savings = FakeSavingsRepository();
    wishlist = FakeWishlistRepository(transactions, savings);
    overview = FakeOverviewRepository(transactions);
    budgets = FakeBudgetRepository(transactions);
    bills = FakeBillRepository(transactions);
    reminders = FakeReminderRepository();
  });

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 1000),
  }) => openTestApp(
    tester,
    size: size,
    transactions: transactions,
    wishlist: wishlist,
    overview: overview,
    budgets: budgets,
    bills: bills,
    reminders: reminders,
    savings: savings,
    chat: chat,
    chatConsent: chatConsent,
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

  group('talking it through', () {
    Future<void> openChat(WidgetTester tester) async {
      await open(tester);
      await tapOn(tester, find.text('Chair'));
      await tapOn(tester, find.text('Talk it through'));
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(field('chat message'), text);
      await tapOn(tester, find.byTooltip('Send'));
    }

    String typed(WidgetTester tester) =>
        tester.widget<TextField>(field('chat message')).controller!.text;

    testWidgets('asks to agree once, then chats', (tester) async {
      wishlist.put('Chair');
      await openChat(tester);
      await type(tester, 'Mine broke');
      expect(find.textContaining('everything you type'), findsOneWidget);
      await tapOn(tester, find.text('Cancel'));
      expect(chat.sent, isEmpty);
      expect(typed(tester), 'Mine broke');

      await tapOn(tester, find.byTooltip('Send'));
      await tapOn(tester, find.text('Agree'));
      expect(find.text('Answer to Mine broke'), findsOneWidget);
      expect(typed(tester), '');
      expect(find.text('Do I really need this?'), findsNothing);
      expect(chat.sent.single.item.name, 'Chair');
      expect(chat.sent.single.item.daysWaited, 7);

      // It is still there after leaving, until starting over.
      await back(tester);
      await tapOn(tester, find.text('Talk it through'));
      expect(find.text('Answer to Mine broke'), findsOneWidget);
      await tapOn(tester, find.text('Start over'));
      await tapOn(tester, find.text('Do I really need this?'));
      expect(chat.sent.last.messages, ['Do I really need this?']);
    });

    testWidgets('gives a message back that was not sent', (tester) async {
      wishlist.put('Chair');
      chat.error = const AppFailure('No connection');
      await openChat(tester);
      await type(tester, 'Hi');
      await tapOn(tester, find.text('Agree'));
      expect(find.text('No connection'), findsOneWidget);
      expect(typed(tester), 'Hi');
      await back(tester);
      await tapOn(tester, find.text('Talk it through'));
      expect(typed(tester), 'Hi');
    });

    testWidgets('a late answer leaves a new message alone', (tester) async {
      wishlist.put('Chair');
      await openChat(tester);
      final gate = chat.gate = Completer();
      await tester.enterText(field('chat message'), 'Old');
      await tapOn(tester, find.byTooltip('Send'));
      await tester.tap(find.text('Agree'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Start over'));
      await tester.pump();
      await tester.enterText(field('chat message'), 'New');
      gate.complete();
      await tester.pumpAndSettle();
      expect(typed(tester), 'New');
      expect(find.text('Answer to Old'), findsNothing);
    });

    testWidgets('stops at ten messages', (tester) async {
      wishlist.put('Chair');
      await openChat(tester);
      for (var i = 0; i < 10; i++) {
        await type(tester, 'm$i');
        if (i == 0) await tapOn(tester, find.text('Agree'));
      }
      expect(field('chat message'), findsNothing);
      expect(find.textContaining('reached its limit'), findsOneWidget);
    });

    testWidgets('is only for undecided items', (tester) async {
      wishlist.put('Chair', status: WishStatus.skipped);
      await open(tester);
      await tapOn(tester, find.text('Chair'));
      expect(find.text('Talk it through'), findsNothing);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      wishlist.put('Chair');
      await start(tester, size: const Size(320, 568));
      await scrollTo(tester, find.text('Wishlist'));
      await tapOn(tester, find.text('Wishlist'));
      await scrollTo(tester, find.text('Chair'));
      await tapOn(tester, find.text('Chair'));
      await scrollTo(tester, find.text('Talk it through'));
      await tapOn(tester, find.text('Talk it through'));
      await type(tester, 'long words ' * 27);
      await tapOn(tester, find.text('Agree'));
      expect(tester.takeException(), isNull);
      expect(chat.sent, hasLength(1));
    });
  });

  testWidgets('keeps the mood and shows it when deciding', (tester) async {
    wishlist.put('Chair');
    await open(tester);
    await tapOn(tester, find.text('Chair'));
    expect(find.textContaining('You felt'), findsNothing);
    await tapOn(tester, find.byTooltip('Edit item'));
    await tapOn(tester, find.text('Stressed'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('You felt stressed when you added this.'), findsOneWidget);
    // A second tap on the same mood takes it back.
    await tapOn(tester, find.byTooltip('Edit item'));
    await tapOn(tester, find.text('Stressed'));
    await tapOn(tester, find.text('Save'));
    expect(find.textContaining('You felt'), findsNothing);
  });

  testWidgets('asks if it was worth it, and sums up the answers', (
    tester,
  ) async {
    void bought(String id, DateTime on, [WishWorth? worth]) => wishlist.put(
      id,
      status: WishStatus.bought,
      mood: WishMood.bored,
      boughtOn: on,
      paid: 5000,
      worth: worth,
    );
    bought('Chair', DateTime(2026, 12, 10));
    bought('New', DateTime(2026, 12, 11));
    bought('Lamp', DateTime(2026, 11, 1), WishWorth.yes);
    bought('Rug', DateTime(2026, 11, 1), WishWorth.no);
    await open(tester);
    expect(find.text('RM 50.00 · bought Thu, 10 Dec 2026'), findsOneWidget);
    expect(find.text('1 of 2 purchases were worth it'), findsOneWidget);
    expect(find.text('RM 50.00 spent on things that were not'), findsOneWidget);
    expect(find.textContaining('You regret'), findsNothing);
    wishlist.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('No'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    wishlist.changeError = null;
    await tapOn(tester, find.text('No'));
    expect(find.text('Was it worth it?'), findsNothing);
    expect(find.text('1 of 3 purchases were worth it'), findsOneWidget);
    expect(
      find.text('You regret 2 of the 3 things you added when you felt bored'),
      findsOneWidget,
    );
    // The answer can be changed on the item's page.
    await tapOn(tester, find.text('Chair'));
    await tapOn(tester, find.text('Yes'));
    await back(tester);
    expect(find.text('2 of 3 purchases were worth it'), findsOneWidget);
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

  testWidgets('a purchase that fails keeps the form', (tester) async {
    wishlist
      ..put('Chair')
      ..changeError = const AppFailure('No luck');
    await open(tester);
    await tapOn(tester, find.text('Chair'));
    await tapOn(tester, find.text('Buy it'));
    await tester.enterText(field('paid amount'), '12.34');
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Confirm purchase'));
    expect(find.text('No luck'), findsWidgets);
    expect(find.text('12.34'), findsOneWidget);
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

  void addSalary(int amount) => transactions.put(
    testTransaction(
      'salary',
      type: EntryType.income,
      categoryId: 'salary',
      amount: amount,
    ),
  );

  testWidgets('weighs prices against the month, what fits first', (
    tester,
  ) async {
    addSalary(100000);
    bills.put('Rent', amount: 60000);
    wishlist
      ..put('Sofa', price: 50000, addedOn: DateTime(2026, 12, 1))
      ..put('Lamp', price: 9000);
    await open(tester);
    expect(find.text('RM 500.00 · Want · Better to wait'), findsOneWidget);
    expect(find.text('RM 90.00 · Want · Fits this month'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Lamp')).dy,
      lessThan(tester.getTopLeft(find.text('Sofa')).dy),
    );
    await tapOn(tester, find.text('Sofa'));
    expect(
      find.text(
        'This is RM 100.00 more than the RM 400.00 you have left this month.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Bills of RM 600.00'), findsOneWidget);
  });

  /// An item with a goal, of which [saved] was put in last month.
  void putWithGoal(String id, {required int price, int saved = 0}) {
    wishlist.put(id, price: price);
    savings
      ..put(id, target: price)
      ..wishIds[id] = id;
    if (saved > 0) {
      savings.entries[id] = SavingsEntryDraft(
        goalId: id,
        type: SavingsType.deposit,
        amount: saved,
        date: DateTime(2026, 11, 30),
      );
    }
  }

  testWidgets('starts a goal, whose target follows the price', (tester) async {
    // Still waiting.
    wishlist.put('Lamp', price: 9000, addedOn: DateTime(2026, 12, 24));
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    savings.changeError = const AppFailure('No connection');
    await tapOn(tester, find.text('Save for this'));
    expect(find.text('No connection'), findsOneWidget);
    await tapOn(tester, find.text('OK'));
    savings.changeError = null;
    await tapOn(tester, find.text('Save for this'));
    expect(find.text('Add money'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Edit goal'));
    expect(find.text('Follows the price on your wishlist'), findsOneWidget);
    expect(tester.widget<TextFormField>(field('target')).enabled, isFalse);
    await tapOn(tester, find.text('Save'));
    await back(tester);
    expect(find.text('RM 90.00 to go'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Edit item'));
    await tester.enterText(field('wish price'), '70');
    await tapOn(tester, find.text('Save'));
    expect(find.text('RM 70.00 to go'), findsOneWidget);
    await tapOn(tester, find.text('Saving for this'));
    expect(find.text('Add money'), findsOneWidget);
  });

  testWidgets('money saved before this month comes off the price', (
    tester,
  ) async {
    addSalary(20000);
    putWithGoal('Sofa', price: 50000, saved: 40000);
    putWithGoal('Desk', price: 90000, saved: 10000);
    putWithGoal('Lamp', price: 30000, saved: 30000);
    await open(tester);
    expect(find.text('RM 500.00 · Want · Fits this month'), findsOneWidget);
    expect(find.text('RM 900.00 · Want · Better to wait'), findsOneWidget);
    await tapOn(tester, find.text('Sofa'));
    expect(
      find.text(
        'The other RM 100.00 is 50% of the RM 200.00 you have left this month.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('The RM 400.00 you saved'), findsOneWidget);
    await back(tester);
    await tapOn(tester, find.text('Desk'));
    expect(
      find.text(
        'The other RM 800.00 is RM 600.00 more than the RM 200.00 you have '
        'left this month.',
      ),
      findsOneWidget,
    );
    await back(tester);
    await tapOn(tester, find.text('Lamp'));
    expect(find.textContaining('You saved enough for it'), findsOneWidget);
  });

  testWidgets('buying deletes the goal unless it is kept', (tester) async {
    putWithGoal('Lamp', price: 9000, saved: 4000);
    putWithGoal('Sofa', price: 9000, saved: 5000);
    await open(tester);
    Future<void> buy(String name, {bool keep = false}) async {
      await tapOn(tester, find.text(name));
      await tapOn(tester, find.text('Buy it'));
      await tapOn(tester, find.text('Food'));
      if (keep) await tapOn(tester, find.text('Delete its savings goal'));
      await tapOn(tester, find.text('Confirm purchase'));
      expect(find.text('Saving for this'), findsNothing);
      await back(tester);
    }

    await buy('Lamp');
    expect(savings.goals.keys, ['Sofa']);
    await buy('Sofa', keep: true);
    expect(savings.goals.keys, ['Sofa']);
    expect(savings.wishIds, isEmpty);
  });

  testWidgets('skipping asks what to do with the goal', (tester) async {
    putWithGoal('Lamp', price: 9000, saved: 4000);
    putWithGoal('Sofa', price: 9000, saved: 5000);
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    await tapOn(tester, find.text('Skip it'));
    expect(find.textContaining('You saved RM 40.00'), findsOneWidget);
    await tapOn(tester, find.text('Cancel'));
    expect(wishlist.changes, isEmpty);
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Delete the goal'));
    expect(savings.goals.keys, ['Sofa']);
    await back(tester);
    await tapOn(tester, find.text('Sofa'));
    await tapOn(tester, find.text('Skip it'));
    await tapOn(tester, find.text('Keep the goal'));
    expect(savings.goals.keys, ['Sofa']);
    expect(savings.wishIds, isEmpty);
  });

  testWidgets('warns about budgets, for all spending and the category', (
    tester,
  ) async {
    addSalary(100000);
    budgets
      ..put('all', limit: 8000)
      ..put('food', categoryId: 'food', limit: 5000);
    wishlist.put('Lamp', price: 9000);
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    expect(find.text('Better to wait'), findsOneWidget);
    expect(find.textContaining('RM 10.00 over your budget'), findsOneWidget);
    await tapOn(tester, find.text('Buy it'));
    expect(find.textContaining('Food budget'), findsNothing);
    await tapOn(tester, find.text('Food'));
    expect(
      find.text(
        'This would put you RM 40.00 over your Food budget this month.',
      ),
      findsOneWidget,
    );
    await tester.enterText(field('paid amount'), '50');
    await tester.pumpAndSettle();
    expect(find.textContaining('Food budget'), findsNothing);
  });

  testWidgets('comparing with the month can be tried again', (tester) async {
    wishlist.put('Lamp');
    await start(tester);
    overview.error = const AppFailure('No connection');
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Lamp'));
    expect(find.textContaining('Could not compare'), findsOneWidget);
    overview.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.textContaining('No income is recorded'), findsOneWidget);
  });

  testWidgets('offers a reminder while waiting', (tester) async {
    wishlist.put('Lamp', addedOn: DateTime(2026, 12, 24));
    await open(tester);
    await tapOn(tester, find.text('Lamp'));
    await tapOn(tester, find.text('Remind me when the wait is over'));
    await tapOn(tester, find.text('Bills and wishlist'));
    expect(reminders.titles, ['Your wait for Lamp is over']);
    await back(tester);
    expect(find.text('Remind me when the wait is over'), findsNothing);
  });

  testWidgets('bill reminders work when the wishlist cannot load', (
    tester,
  ) async {
    reminders.settings = const ReminderSettings(enabled: true);
    wishlist.loadError = const AppFailure('The database is not set up yet.');
    bills.put('Rent');
    await start(tester);
    expect(reminders.titles, contains('Rent is due today'));
  });

  testWidgets('answers fit a small phone with large text', (tester) async {
    wishlist.put(
      'A very long item name that does not fit on one line at all',
      price: 100000000000,
      status: WishStatus.bought,
      boughtOn: DateTime(2026, 12, 1),
    );
    await start(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Wishlist'));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('No'));
    expect(tester.takeException(), isNull);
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
    savings
      ..put(name, target: 100000000000, saved: 99999999999)
      ..wishIds[name] = name;
    await start(tester, size: const Size(320, 568));
    await scrollTo(tester, find.text('Wishlist'));
    await tapOn(tester, find.text('Wishlist'));
    await tapOn(tester, find.text(name));
    await scrollTo(tester, find.text('Buy it'));
    await tapOn(tester, find.text('Buy it'));
    expect(tester.takeException(), isNull);
  });
}
