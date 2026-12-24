import '../../bills/model/bill.dart';

/// Kept on this device, so each phone has its own.
class ReminderSettings {
  final bool enabled;

  /// Time of day to remind, in minutes after midnight.
  final int minuteOfDay;
  const ReminderSettings({this.enabled = false, this.minuteOfDay = 9 * 60});
}

class BillReminder {
  final DateTime at;
  final String title;
  const BillReminder(this.at, this.title);

  @override
  bool operator ==(Object other) =>
      other is BillReminder && other.at == at && other.title == title;

  @override
  int get hashCode => Object.hash(at, title);
}

/// iPhones keep at most 64 waiting notifications per app.
const maxReminders = 60;

/// How far ahead overdue reminders are scheduled. Opening the app starts the
/// count again.
const overdueDays = 30;

/// The reminders still to come, earliest first: one the day before each bill
/// is due, one on the day, and then one a day for everything overdue. They
/// leave out the amount, because notifications can be read on the lock screen.
List<BillReminder> billReminders(
  Iterable<Bill> bills,
  ReminderSettings settings,
  DateTime now,
) {
  if (!settings.enabled) return const [];
  final reminders = <BillReminder>[];
  DateTime timeOn(int year, int month, int day) => DateTime(
    year,
    month,
    day,
    settings.minuteOfDay ~/ 60,
    settings.minuteOfDay % 60,
  );
  for (final bill in bills) {
    final due = bill.dueDate;
    if (due == null) continue;
    for (final (daysBefore, day) in const [(1, 'tomorrow'), (0, 'today')]) {
      final at = timeOn(due.year, due.month, due.day - daysBefore);
      if (at.isAfter(now)) {
        reminders.add(BillReminder(at, '${bill.name} is due $day'));
      }
    }
  }
  for (var i = 0; i <= overdueDays; i++) {
    final at = timeOn(now.year, now.month, now.day + i);
    if (!at.isAfter(now)) continue;
    final day = DateTime(at.year, at.month, at.day);
    final overdue = [
      for (final bill in bills)
        if (bill.dueDate?.isBefore(day) ?? false) bill,
    ];
    if (overdue.isEmpty) continue;
    reminders.add(
      BillReminder(
        at,
        overdue.length == 1
            ? '${overdue.single.name} is overdue'
            : '${overdue.length} bills are overdue',
      ),
    );
  }
  reminders.sort((a, b) => a.at.compareTo(b.at));
  return reminders.take(maxReminders).toList();
}
