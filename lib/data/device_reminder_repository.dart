import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:timezone/timezone.dart' as tz;

import '../features/budgets/model/budget.dart';
import '../features/budgets/model/budget_alert.dart';
import '../features/budgets/model/budget_alert_repository.dart';
import '../features/reminders/model/reminder.dart';
import '../features/reminders/model/reminder_repository.dart';
import '../models/finance.dart';

/// Notifications from the phone itself, without a server.
class DeviceReminderRepository
    implements ReminderRepository, BudgetAlertRepository {
  static const _key = 'bill_reminders';
  static const _levelsKey = 'budget_alerts';
  static const _renewedKey = 'reminders_renewed';

  /// Reminders use the ids below this one, and budget alerts the rest, so each
  /// can be cleared without the other.
  static const _firstAlertId = 1000;
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'Reminders',
      channelDescription:
          'Bills that are due, wishlist waits that are over, and cash reviews',
    ),
    iOS: DarwinNotificationDetails(),
  );
  static const _alertDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'budget_alerts',
      'Budget alerts',
      channelDescription: 'Budgets that are near or over their limit',
    ),
    iOS: DarwinNotificationDetails(),
  );
  final FlutterSecureStorage _storage;
  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _now;
  Future<void>? _ready;
  DeviceReminderRepository(
    this._storage,
    this._plugin, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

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
      // These are missing in settings saved before they existed.
      budgets: json['budgets'] as bool? ?? false,
      cashReview: json['review'] as bool? ?? false,
      reviewDay: json['reviewDay'] as int? ?? DateTime.sunday,
      minuteOfDay: json['minute'] as int,
    );
  }

  @override
  Future<void> saveSettings(ReminderSettings settings) => _storage.write(
    key: _key,
    value: jsonEncode({
      'enabled': settings.enabled,
      'budgets': settings.budgets,
      'review': settings.cashReview,
      'reviewDay': settings.reviewDay,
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
  Future<void> replaceAll(
    List<Reminder> reminders, {
    List<Reminder> due = const [],
  }) async {
    await _initialize();
    final renewal = _renewal();
    final renewed = await _lastRenewal() == renewal;
    // Asked from the phone, because the app may have restarted since. A
    // delivered reminder is no longer waiting.
    final used = <int>{};
    final missing = [...reminders];
    final onTheirWay = {for (final reminder in due) _payload(reminder)};
    for (final waiting in await _plugin.pendingNotificationRequests()) {
      if (onTheirWay.contains(waiting.payload)) {
        used.add(waiting.id);
        continue;
      }
      // Each change makes Android's list of reminders be written again, so the
      // ones that are still right are left alone.
      final same = renewed
          ? missing.indexWhere(
              (reminder) =>
                  _payload(reminder) == waiting.payload &&
                  reminder.body == waiting.body,
            )
          : -1;
      if (same >= 0) {
        missing.removeAt(same);
        used.add(waiting.id);
      } else {
        await _plugin.cancel(id: waiting.id);
      }
    }
    final titles = {
      for (final reminder in [...due, ...reminders]) reminder.title,
    };
    for (final shown in await _plugin.getActiveNotifications()) {
      final id = shown.id;
      if (id == null || id >= _firstAlertId) continue;
      if (titles.contains(shown.title)) {
        used.add(id);
      } else {
        await _plugin.cancel(id: id);
      }
    }
    var id = -1;
    for (final reminder in missing) {
      do {
        id++;
      } while (used.contains(id));
      await _plugin.zonedSchedule(
        id: id,
        payload: _payload(reminder),
        title: reminder.title,
        body: reminder.body,
        // One fixed moment, already worked out in the phone's own time zone.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: _details,
        // Android may deliver these up to about an hour late, or later in battery
        // saver, but they need no special alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    if (!renewed) await _saveRenewal(renewal);
  }

  /// Everything is scheduled again when this changes: once a day, because
  /// Android drops the alarms of an app that is forced to stop but the list of
  /// waiting reminders still has them, and in another time zone, where the same
  /// time of day is another moment.
  String _renewal() {
    final now = _now();
    return '${dateOf(now)} ${now.timeZoneName} ${now.timeZoneOffset}';
  }

  /// Null when unknown, which only means scheduling everything again.
  Future<String?> _lastRenewal() async {
    try {
      return await _storage.read(key: _renewedKey);
    } on Exception {
      return null;
    }
  }

  Future<void> _saveRenewal(String renewal) async {
    try {
      await _storage.write(key: _renewedKey, value: renewal);
    } on Exception {
      // The reminders are scheduled. The next time does it all again.
    }
  }

  @override
  Future<Map<String, BudgetStatus>> loadLevels(String accountId) async {
    final text = await _storage.read(key: _levelsKey);
    if (text == null) return const {};
    final json = jsonDecode(text) as Map<String, dynamic>;
    if (json['account'] != accountId) return const {};
    return {
      for (final MapEntry(key: id, value: name)
          in (json['levels'] as Map<String, dynamic>).entries)
        id: BudgetStatus.values.byName(name as String),
    };
  }

  @override
  Future<void> saveLevels(String accountId, Map<String, BudgetStatus> levels) =>
      _storage.write(
        key: _levelsKey,
        value: jsonEncode({
          'account': accountId,
          'levels': {
            for (final MapEntry(key: id, value: status) in levels.entries)
              id: status.name,
          },
        }),
      );

  @override
  Future<void> show(BudgetAlert alert) async {
    await _initialize();
    await _plugin.show(
      id: _alertId(alert.budgetId),
      title: alert.title,
      body: 'Open Money Saver to see your budgets for this month.',
      notificationDetails: _alertDetails,
    );
  }

  @override
  Future<void> hide(String budgetId) async {
    await _initialize();
    await _plugin.cancel(id: _alertId(budgetId));
  }

  @override
  Future<void> hideAll() async {
    await _initialize();
    for (final shown in await _plugin.getActiveNotifications()) {
      final id = shown.id;
      if (id != null && id >= _firstAlertId) await _plugin.cancel(id: id);
    }
  }

  /// Recognizes a reminder among the ones the phone holds.
  static String _payload(Reminder reminder) =>
      '${reminder.at.toIso8601String()} ${reminder.title}';

  /// The same for a budget every time, from the start of its UUID.
  static int _alertId(String budgetId) =>
      _firstAlertId + int.parse(budgetId.substring(0, 7), radix: 16);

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
