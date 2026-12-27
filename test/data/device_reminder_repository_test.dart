import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/device_reminder_repository.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/budgets/model/budget_alert.dart';
import 'package:pratical/features/reminders/model/reminder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> calls;
  late DeviceReminderRepository repository;

  /// Notifications the phone is showing or has waiting.
  late List<Map<String, Object?>> shown, waiting;

  /// The method that the phone refuses.
  String? failing;
  setUp(() {
    calls = [];
    shown = [];
    waiting = [];
    failing = null;
    FlutterSecureStorage.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (call) async {
            calls.add(call);
            if (call.method == failing) throw PlatformException(code: 'no');
            return switch (call.method) {
              'getActiveNotifications' => shown,
              'pendingNotificationRequests' => waiting,
              'initialize' => true,
              _ => null,
            };
          },
        );
    repository = DeviceReminderRepository(
      const FlutterSecureStorage(),
      FlutterLocalNotificationsPlugin(),
    );
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('remembers the settings', () async {
    expect((await repository.loadSettings()).enabled, isFalse);
    await repository.saveSettings(
      const ReminderSettings(
        enabled: true,
        budgets: true,
        cashReview: true,
        reviewDay: DateTime.friday,
        minuteOfDay: 600,
      ),
    );
    final saved = await repository.loadSettings();
    expect(saved.enabled, isTrue);
    expect(saved.budgets, isTrue);
    expect(saved.cashReview, isTrue);
    expect(saved.reviewDay, DateTime.friday);
    expect(saved.minuteOfDay, 600);
  });

  test('reads settings saved by an older version', () async {
    FlutterSecureStorage.setMockInitialValues({
      'bill_reminders': '{"enabled":true,"minute":600}',
    });
    final saved = await repository.loadSettings();
    expect(saved.enabled, isTrue);
    expect(saved.budgets, isFalse);
    expect(saved.cashReview, isFalse);
    expect(saved.reviewDay, DateTime.sunday);
  });

  test('remembers budget levels for one account', () async {
    expect(await repository.loadLevels('a'), isEmpty);
    await repository.saveLevels('a', {'b': BudgetStatus.over});
    expect(await repository.loadLevels('a'), {'b': BudgetStatus.over});
    expect(await repository.loadLevels('other'), isEmpty);
  });

  test('reminders and budget alerts are cleared separately', () async {
    const budget = '0000abc1-0000-4000-8000-000000000000';
    await repository.show(const BudgetAlert(budget, 'You are over'));
    final alert =
        (calls.singleWhere((c) => c.method == 'show').arguments as Map)['id']
            as int;
    shown = [
      {'id': 3, 'title': 'Rent is overdue'},
      {'id': alert, 'title': 'You are over'},
    ];
    List<Object?> cancelled() => [
      for (final call in calls)
        if (call.method == 'cancel') (call.arguments as Map)['id'],
    ];

    await repository.replaceAll(const []);
    expect(cancelled(), [3]);
    calls.clear();
    await repository.hideAll();
    expect(cancelled(), [alert]);
    calls.clear();
    await repository.hide(budget);
    expect(cancelled(), [alert]);
  });

  test('clears everything, then schedules at the right moment', () async {
    final at = DateTime.now().add(const Duration(days: 2));
    await repository.replaceAll([
      Reminder.bill(at, 'Rent is due tomorrow'),
      Reminder.wish(at, 'Your wait for Chair is over'),
    ]);
    expect(
      [for (final call in calls) call.method],
      [
        'initialize',
        'pendingNotificationRequests',
        'getActiveNotifications',
        'zonedSchedule',
        'zonedSchedule',
      ],
    );
    final first = calls[3].arguments as Map;
    expect(first['title'], 'Rent is due tomorrow');
    expect(first['body'], contains('mark it as paid'));
    expect((calls[4].arguments as Map)['body'], contains('skip it'));
    expect(first['timeZoneName'], 'Etc/UTC');
    expect(
      DateTime.parse('${first['scheduledDateTime']}Z')
          .difference(at.toUtc())
          .inSeconds,
      0,
    );
    expect(first['id'], isNot((calls[4].arguments as Map)['id']));
  });

  test('keeps a reminder on its way, and replaces the rest', () async {
    final past = DateTime.now().subtract(const Duration(minutes: 2));
    final later = DateTime.now().add(const Duration(days: 1));
    await repository.replaceAll([
      Reminder.cashReview(later),
      Reminder.bill(later, 'Old bill is due today'),
    ]);
    List<Map<Object?, Object?>> scheduled() => [
      for (final call in calls)
        if (call.method == 'zonedSchedule') call.arguments as Map,
    ];
    // As the phone would hold them, once the first one's time has passed.
    final due = Reminder.cashReview(past);
    final payload = '${past.toIso8601String()} ${due.title}';
    waiting = [
      {'id': 0, 'title': due.title, 'body': due.body, 'payload': payload},
      {
        'id': 1,
        'title': scheduled().last['title'],
        'body': '',
        'payload': scheduled().last['payload'],
      },
    ];
    shown = [
      {'id': 2, 'title': 'Rent is overdue'},
      {'id': 4, 'title': 'Paid is overdue'},
    ];
    calls.clear();
    await repository.replaceAll(
      [Reminder.bill(later, 'Rent is overdue'), Reminder.cashReview(later)],
      due: [due, Reminder.bill(past, 'Delivered already')],
    );
    expect(
      [
        for (final call in calls)
          if (call.method == 'cancel') (call.arguments as Map)['id'],
      ],
      [1, 4],
    );
    expect([for (final call in scheduled()) call['id']], [1, 3]);
  });

  group('scheduling again', () {
    final start = DateTime(2030, 1, 7, 8);
    final rent = Reminder.bill(DateTime(2030, 1, 8, 9), 'Rent is due today');
    final review = Reminder.cashReview(DateTime(2030, 1, 13, 9));

    /// Like a new start of the app, with only what the phone has kept.
    Future<void> openApp(List<Reminder> reminders, {DateTime? now}) {
      calls.clear();
      return DeviceReminderRepository(
        const FlutterSecureStorage(),
        FlutterLocalNotificationsPlugin(),
        now: () => now ?? start,
      ).replaceAll(reminders);
    }

    List<Map<Object?, Object?>> sent(String method) => [
      for (final call in calls)
        if (call.method == method) call.arguments as Map,
    ];
    List<Object?> ids(String method) => [
      for (final arguments in sent(method)) arguments['id'],
    ];

    /// The phone now holds what was just scheduled.
    void hold() => waiting = [
      for (final arguments in sent('zonedSchedule'))
        {
          for (final key in ['id', 'title', 'body', 'payload'])
            key: arguments[key],
        },
    ];

    test('leaves unchanged reminders alone', () async {
      await openApp([rent, review]);
      expect(ids('zonedSchedule'), [0, 1]);
      hold();
      await openApp([rent, review]);
      expect(ids('cancel'), isEmpty);
      expect(ids('zonedSchedule'), isEmpty);
    });

    test('changes only what is different, without reusing an id', () async {
      await openApp([rent, review]);
      hold();
      final water = Reminder.bill(rent.at, 'Water is due today');
      await openApp([water, review]);
      expect(ids('cancel'), [0]);
      expect(ids('zonedSchedule'), [0]);
      expect(sent('zonedSchedule').single['title'], water.title);

      // The review has id 1.
      waiting = [waiting.last];
      await openApp([water, rent, review]);
      expect(ids('cancel'), isEmpty);
      expect(ids('zonedSchedule'), [0, 2]);
    });

    test('replaces a reminder with another time or text', () async {
      await openApp([rent, review]);
      hold();
      await openApp([
        Reminder(rent.at, rent.title, 'New text'),
        Reminder.cashReview(review.at.add(const Duration(hours: 1))),
      ]);
      expect(ids('cancel'), [0, 1]);
      expect(ids('zonedSchedule'), [0, 1]);
    });

    test('keeps one for each of two equal reminders', () async {
      await openApp([rent, rent]);
      hold();
      await openApp([rent, rent]);
      expect(ids('zonedSchedule'), isEmpty);
      await openApp([rent]);
      expect(ids('cancel'), [1]);
      expect(ids('zonedSchedule'), isEmpty);
    });

    test('schedules everything again once a day', () async {
      await openApp([rent, review]);
      hold();
      final tomorrow = DateTime(2030, 1, 8, 8);
      await openApp([rent, review], now: tomorrow);
      expect(ids('cancel'), [0, 1]);
      expect(ids('zonedSchedule'), [0, 1]);
      hold();
      await openApp([rent, review], now: tomorrow);
      expect(ids('cancel'), isEmpty);
      expect(ids('zonedSchedule'), isEmpty);
    });

    test('tries everything again after a failure', () async {
      await openApp([rent, review]);
      hold();
      final tomorrow = DateTime(2030, 1, 8, 8);
      failing = 'zonedSchedule';
      await expectLater(
        openApp([rent, review], now: tomorrow),
        throwsA(isA<PlatformException>()),
      );
      failing = null;
      await openApp([rent, review], now: tomorrow);
      expect(ids('zonedSchedule'), [0, 1]);
    });
  });

  test('is only for phones', () {
    expect(repository.supported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(repository.supported, isFalse);
  });
}
