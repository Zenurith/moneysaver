import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:timezone/timezone.dart' as tz;

import '../features/reminders/model/bill_reminder.dart';
import '../features/reminders/model/reminder_repository.dart';

/// Notifications scheduled on the phone itself, without a server.
class DeviceReminderRepository implements ReminderRepository {
  static const _key = 'bill_reminders';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'Bill reminders',
      channelDescription: 'When bills are nearly due, due or overdue',
    ),
    iOS: DarwinNotificationDetails(),
  );
  final FlutterSecureStorage _storage;
  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;
  DeviceReminderRepository(this._storage, this._plugin);

  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<ReminderSettings> loadSettings() async {
    final text = await _storage.read(key: _key);
    if (text == null) return const ReminderSettings();
    final json = jsonDecode(text) as Map<String, dynamic>;
    return ReminderSettings(
      enabled: json['enabled'] as bool,
      minuteOfDay: json['minute'] as int,
    );
  }

  @override
  Future<void> saveSettings(ReminderSettings settings) => _storage.write(
    key: _key,
    value: jsonEncode({
      'enabled': settings.enabled,
      'minute': settings.minuteOfDay,
    }),
  );

  @override
  Future<bool> allowed() async {
    await _initialize();
    return await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
  }

  @override
  Future<bool> requestPermission() async {
    await _initialize();
    return await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  @override
  Future<void> replaceAll(List<BillReminder> reminders) async {
    await _initialize();
    await _plugin.cancelAll();
    for (final (id, reminder) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: 'Open Money Saver to see it or mark it as paid.',
        // One fixed moment, already worked out in the phone's own time zone.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: _details,
        // Android may deliver these up to about an hour late, or later in battery
        // saver, but they need no special alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// Does not ask for permission; that waits until reminders are turned on.
  Future<void> _initialize() async {
    try {
      await (_ready ??= _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      ));
    } catch (_) {
      _ready = null;
      rethrow;
    }
  }
}
