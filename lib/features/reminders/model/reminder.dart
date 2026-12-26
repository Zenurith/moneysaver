import '../../bills/model/bill.dart';
import '../../wishlist/model/wish.dart';

/// Kept on this device, so each phone has its own.
class ReminderSettings {
  /// Reminders for bills and the wishlist.
  final bool enabled;

  /// Alerts when a budget is near or over its limit.
  final bool budgets;

  /// Time of day for bills and the wishlist, in minutes after midnight.
  final int minuteOfDay;
  const ReminderSettings({
    this.enabled = false,
    this.budgets = false,
    this.minuteOfDay = 9 * 60,
  });

  bool get anyOn => enabled || budgets;

  ReminderSettings copyWith({bool? enabled, bool? budgets, int? minuteOfDay}) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        budgets: budgets ?? this.budgets,
        minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      );
}

class Reminder {
  final DateTime at;
  final String title, body;
  const Reminder(this.at, this.title, this.body);
  const Reminder.bill(DateTime at, String title)
    : this(at, title, 'Open Money Saver to see it or mark it as paid.');
  const Reminder.wish(DateTime at, String title)
    : this(at, title, 'Open Money Saver to buy it or skip it.');

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.at == at &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(at, title, body);
}

/// iPhones keep at most 64 waiting notifications per app.
const maxReminders = 60;

/// How far ahead overdue reminders are scheduled. Opening the app starts the
/// count again.
const overdueDays = 30;

/// The reminders still to come, earliest first: one the day before each bill
/// is due, one on the day, and then one a day for everything overdue. Each
/// wishlist item gets one, on the day its wait is over. They leave out the
/// amount, because notifications can be read on the lock screen.
List<Reminder> upcomingReminders(
  Iterable<Bill> bills,
  Iterable<Wish> wishes,
  ReminderSettings settings,
  DateTime now,
) {
  if (!settings.enabled) return const [];
  final reminders = <Reminder>[];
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
        reminders.add(Reminder.bill(at, '${bill.name} is due $day'));
      }
    }
  }
  for (final wish in wishes) {
    if (wish.status != WishStatus.waiting) continue;
    final ready = wish.readyOn;
    final at = timeOn(ready.year, ready.month, ready.day);
    if (at.isAfter(now)) {
      reminders.add(Reminder.wish(at, 'Your wait for ${wish.name} is over'));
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
      Reminder.bill(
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
