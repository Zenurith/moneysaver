import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/reminders/presenter/reminder_presenter.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

import '../../../support/fake_reminder_repository.dart';

void main() {
  late FakeReminderRepository repository;
  late ReminderPresenter presenter;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 12, 24, 15);
    repository = FakeReminderRepository()
      ..settings = const ReminderSettings(enabled: true);
    presenter = ReminderPresenter(repository, now: () => now);
  });
  tearDown(() => presenter.dispose());

  List<Bill> bills(String name) => [
    Bill(
      id: name,
      name: name,
      categoryId: 'c',
      amount: 1,
      repeat: BillRepeat.monthly,
      dueDate: DateTime(2026, 12, 25),
    ),
  ];
  Future<void> start([String name = 'Rent']) async {
    await presenter.load();
    await presenter.setAccount('a');
    await presenter.setWishes(const []);
    await presenter.setBills(bills(name));
  }

  test('follows the bills, without repeating the same work', () async {
    await start();
    expect(repository.titles, ['Rent is due today', 'Rent is overdue']);
    await presenter.setBills(bills('Rent'));
    expect(repository.schedules, hasLength(1));
    await presenter.setBills([]);
    expect(repository.titles, isEmpty);
  });

  test('keeps reminders until the account and bills are known', () async {
    await presenter.load();
    await presenter.setBills(null);
    expect(repository.schedules, isEmpty);
    await presenter.setAccount('a');
    await presenter.setBills(null);
    expect(repository.schedules, isEmpty);
  });

  test('leaves alone what is due today and may still be on its way', () async {
    await start();
    now = DateTime(2026, 12, 25, 9, 1);
    await presenter.setBills([...bills('Rent'), ...bills('Phone')]);
    expect(repository.due.last, [
      Reminder.bill(DateTime(2026, 12, 25, 9), 'Rent is due today'),
      Reminder.bill(DateTime(2026, 12, 25, 9), 'Phone is due today'),
    ]);
    expect(repository.schedules.last.first.at, DateTime(2026, 12, 26, 9));
    await presenter.setBills(bills('Phone'));
    expect(repository.due.last.single.title, 'Phone is due today');
    // The next day "today" would be wrong.
    now = DateTime(2026, 12, 26, 8);
    await presenter.setBills(bills('Phone'));
    expect(repository.due.last, isEmpty);
  });

  test('a restarted app leaves them alone too', () async {
    now = DateTime(2026, 12, 25, 9, 1);
    await start();
    expect(repository.due.single.single.title, 'Rent is due today');
  });

  test('a late reminder survives midnight for an hour', () async {
    repository.settings = const ReminderSettings(
      cashReview: true,
      reviewDay: DateTime.thursday,
      minuteOfDay: 23 * 60 + 50,
    );
    now = DateTime(2026, 12, 25, 0, 20);
    await presenter.load();
    await presenter.setAccount('a');
    expect(repository.due.last, [
      Reminder.cashReview(DateTime(2026, 12, 24, 23, 50)),
    ]);
    now = DateTime(2026, 12, 25, 1);
    await presenter.setReviewDay(DateTime.thursday);
    expect(repository.due.last, isEmpty);
  });

  test('waits for the wishlist, then follows it', () async {
    await presenter.load();
    await presenter.setAccount('a');
    await presenter.setBills(const []);
    await presenter.setWishes(null);
    expect(repository.schedules, isEmpty);
    await presenter.setWishes([
      Wish(
        id: 'w',
        name: 'Chair',
        price: 1,
        kind: WishKind.want,
        addedOn: DateTime(2026, 12, 24),
        waitDays: 3,
      ),
    ]);
    expect(repository.titles, ['Your wait for Chair is over']);
    await presenter.setWishes([]);
    expect(repository.titles, isEmpty);
  });

  test('signing out clears them', () async {
    await start();
    await presenter.setAccount(null);
    expect(repository.titles, isEmpty);
  });

  test('sign-out during an update still ends with nothing', () async {
    repository.gate = Completer();
    final started = start();
    await pumpEventQueue();
    unawaited(presenter.setAccount(null));
    repository.gate!.complete();
    await started;
    await pumpEventQueue();
    expect(repository.titles, isEmpty);
  });

  test('turning on asks for permission, and off clears', () async {
    repository.settings = const ReminderSettings();
    await start();
    expect(repository.titles, isEmpty);
    await presenter.setEnabled(true);
    expect(repository.settings.enabled, isTrue);
    expect(repository.titles, ['Rent is due today', 'Rent is overdue']);
    await presenter.setEnabled(false);
    expect(repository.titles, isEmpty);
  });

  test('stays off when permission is refused', () async {
    repository
      ..settings = const ReminderSettings()
      ..permission = false;
    await start();
    await presenter.setEnabled(true);
    expect(repository.settings.enabled, isFalse);
    expect(presenter.state.settings!.enabled, isFalse);
    expect(presenter.state.busy, isFalse);
    expect(presenter.state.error, contains('blocked'));
  });

  test('budget alerts have their own switch', () async {
    repository
      ..settings = const ReminderSettings(minuteOfDay: 600)
      ..permission = false;
    await start();
    await presenter.setBudgets(true);
    expect(repository.settings.budgets, isFalse);
    expect(presenter.state.error, contains('blocked'));
    repository.permission = true;
    await presenter.setBudgets(true);
    expect(repository.settings.budgets, isTrue);
    expect(repository.settings.enabled, isFalse);
    expect(repository.settings.minuteOfDay, 600);
    expect(repository.titles, isEmpty, reason: 'bills stay off');
    repository.permission = false;
    await presenter.checkPermission();
    expect(presenter.state.blocked, isTrue);
  });

  test('the cash review works without bills, on the chosen day', () async {
    repository.settings = const ReminderSettings();
    await presenter.load();
    await presenter.setAccount('a');
    // The bills never load.
    await presenter.setCashReview(true);
    expect(repository.settings.enabled, isFalse);
    // Now is Thursday 24 December.
    expect(repository.schedules.last.first.at, DateTime(2026, 12, 27, 9));
    await presenter.setReviewDay(DateTime.friday);
    expect(repository.schedules.last.first.at, DateTime(2026, 12, 25, 9));
    await presenter.setTime(20 * 60);
    expect(repository.schedules.last.first.at, DateTime(2026, 12, 25, 20));
    await presenter.setCashReview(false);
    expect(repository.titles, isEmpty);
    expect(repository.settings.reviewDay, DateTime.friday);
  });

  test('changing the time moves them', () async {
    await start();
    await presenter.setTime(20 * 60 + 15);
    expect(repository.settings.minuteOfDay, 1215);
    expect(repository.schedules.last.first.at, DateTime(2026, 12, 24, 20, 15));
  });

  test('notices when notifications were blocked later', () async {
    await start();
    repository.permission = false;
    await presenter.checkPermission();
    expect(presenter.state.blocked, isTrue);
    repository.permission = true;
    await presenter.checkPermission();
    expect(presenter.state.blocked, isFalse);
  });

  test('reports a failure and tries again on the next change', () async {
    repository.error = Exception('raw');
    await start();
    expect(presenter.state.error, contains('could not be updated'));
    repository.error = null;
    await presenter.setBills(bills('Rent'));
    expect(repository.titles, ['Rent is due today', 'Rent is overdue']);
  });

  test('does nothing on unsupported devices', () async {
    repository.supported = false;
    await start();
    await presenter.setEnabled(true);
    expect(presenter.state.settings, isNull);
    expect(repository.schedules, isEmpty);
  });

  test('settings that cannot be read leave the reminders alone', () async {
    repository.settingsError = StateError('locked');
    await start();
    expect(repository.schedules, isEmpty);
    expect(presenter.state.settings, isNull);
    expect(presenter.state.error, contains('could not be read'));
    await presenter.setEnabled(false);
    expect(repository.settings.enabled, isTrue, reason: 'nothing overwritten');

    repository.settingsError = null;
    await presenter.load();
    expect(presenter.state.error, isNull);
    expect(repository.titles, ['Rent is due today', 'Rent is overdue']);
  });

  test('signing out clears them even when the settings are unknown', () async {
    repository.settingsError = StateError('locked');
    await start();
    await presenter.setAccount(null);
    expect(repository.schedules.single, isEmpty);
  });
}
