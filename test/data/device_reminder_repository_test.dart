import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/device_reminder_repository.dart';
import 'package:pratical/features/reminders/model/reminder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> calls;
  late DeviceReminderRepository repository;
  setUp(() {
    calls = [];
    FlutterSecureStorage.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (call) async {
            calls.add(call);
            return call.method == 'cancelAll' ? null : true;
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
      const ReminderSettings(enabled: true, minuteOfDay: 600),
    );
    final saved = await repository.loadSettings();
    expect(saved.enabled, isTrue);
    expect(saved.minuteOfDay, 600);
  });

  test('clears everything, then schedules at the right moment', () async {
    final at = DateTime.now().add(const Duration(days: 2));
    await repository.replaceAll([
      Reminder.bill(at, 'Rent is due tomorrow'),
      Reminder.wish(at, 'Your wait for Chair is over'),
    ]);
    expect(
      [for (final call in calls) call.method],
      ['initialize', 'cancelAll', 'zonedSchedule', 'zonedSchedule'],
    );
    final first = calls[2].arguments as Map;
    expect(first['title'], 'Rent is due tomorrow');
    expect(first['body'], contains('mark it as paid'));
    expect((calls[3].arguments as Map)['body'], contains('skip it'));
    expect(first['timeZoneName'], 'Etc/UTC');
    expect(
      DateTime.parse('${first['scheduledDateTime']}Z')
          .difference(at.toUtc())
          .inSeconds,
      0,
    );
    expect(first['id'], isNot((calls[3].arguments as Map)['id']));
  });

  test('is only for phones', () {
    expect(repository.supported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(repository.supported, isFalse);
  });
}
