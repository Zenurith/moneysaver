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

  test('a reminder still on its way survives opening the app', () async {
    await start();
    now = DateTime(2026, 12, 25, 9, 1);
    // The bills load again, unchanged.
    await presenter.setBills(bills('Rent'));
    expect(repository.schedules, hasLength(1));
    // An hour later, the list is brought up to date.
    now = DateTime(2026, 12, 25, 10, 1);
    await presenter.setBills(bills('Rent'));
    expect(repository.schedules, hasLength(2));
  });

  test('paying a bill cancels its reminder even if on its way', () async {
    await start();
    now = DateTime(2026, 12, 25, 9, 1);
    await presenter.setBills(bills('Phone'));
    expect(repository.titles, ['Phone is overdue']);
    await presenter.setBills([]);
    expect(repository.titles, isEmpty);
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
}
