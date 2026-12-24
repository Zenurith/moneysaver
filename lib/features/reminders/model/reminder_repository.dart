import 'bill_reminder.dart';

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

  /// Clears every notification, shown or waiting, and schedules [reminders].
  Future<void> replaceAll(List<BillReminder> reminders);
}
