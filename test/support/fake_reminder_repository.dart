import 'dart:async';

import 'package:pratical/features/reminders/model/bill_reminder.dart';
import 'package:pratical/features/reminders/model/reminder_repository.dart';

class FakeReminderRepository implements ReminderRepository {
  @override
  bool supported = true;
  ReminderSettings settings = const ReminderSettings();
  bool permission = true;
  Object? error;
  Completer<void>? gate;

  /// Every schedule sent to the device, the latest last.
  final schedules = <List<BillReminder>>[];

  /// The latest titles without repeats.
  List<String> get titles => [
    ...{for (final r in schedules.last) r.title},
  ];

  @override
  Future<ReminderSettings> loadSettings() async => settings;
  @override
  Future<void> saveSettings(ReminderSettings settings) async =>
      this.settings = settings;
  @override
  Future<bool> allowed() async => permission;
  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<void> replaceAll(List<BillReminder> reminders) async {
    await gate?.future;
    if (error != null) throw error!;
    schedules.add(reminders);
  }
}
