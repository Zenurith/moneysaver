import 'reminder.dart';

/// This device's notifications and reminder settings.
abstract interface class ReminderRepository {
  /// False on devices without scheduled notifications, such as in a browser.
  bool get supported;
  Future<ReminderSettings> loadSettings();
  Future<void> saveSettings(ReminderSettings settings);

  /// Whether the device lets the app show notifications.
  Future<bool> allowed();

  /// Asks the user if needed. Returns whether notifications are allowed.
  Future<bool> requestPermission();

  /// Schedules [reminders] in place of the earlier ones, shown or waiting.
  ///
  /// The phone may deliver late, so a reminder can still be on its way after its
  /// time. Those also in [due] are left alone, and so are the ones on show whose
  /// title is still in either list. Budget alerts stay.
  Future<void> replaceAll(
    List<Reminder> reminders, {
    List<Reminder> due = const [],
  });
}
