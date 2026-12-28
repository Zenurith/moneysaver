import '../../bills/model/bill.dart';
import '../../wishlist/model/wish.dart';

/// Kept on this device, so each phone has its own.
class ReminderSettings {
  /// Reminders for bills and the wishlist.
  final bool enabled;

  /// Alerts when a budget is near or over its limit.
  final bool budgets;

  /// A weekly reminder to compare the money accounts with the real money.
  final bool cashReview;

  /// From [DateTime.monday] to [DateTime.sunday].
  final int reviewDay;

  /// Time of day for everything but budgets, in minutes after midnight.
  final int minuteOfDay;
  const ReminderSettings({
    this.enabled = false,
    this.budgets = false,
    this.cashReview = false,
    this.reviewDay = DateTime.sunday,
    this.minuteOfDay = 9 * 60,
  });

  /// Whether anything is sent at [minuteOfDay].
  bool get anyTimed => enabled || cashReview;
  bool get anyOn => anyTimed || budgets;

  ReminderSettings copyWith({
    bool? enabled,
    bool? budgets,
    bool? cashReview,
    int? reviewDay,
    int? minuteOfDay,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    budgets: budgets ?? this.budgets,
    cashReview: cashReview ?? this.cashReview,
    reviewDay: reviewDay ?? this.reviewDay,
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
  const Reminder.review(DateTime at, String title)
    : this(at, title, 'Open Money Saver to answer.');
  const Reminder.cashReview(DateTime at)
    : this(
        at,
        'Time to check your money',
        'Count your cash and look at your bank balance. If one differs, '
            'correct it under Money accounts.',
      );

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

/// How many weekly reviews are scheduled ahead, renewed in the same way.
const reviewWeeks = 8;

/// The reminders still to come, earliest first: one the day before each bill
/// is due, one on the day, and then one a day for everything overdue. Each
/// wishlist item gets one on the day its wait is over, and one some time after
/// it is bought, to ask whether it was worth it. The cash review comes once a week and does not depend on the others. They leave out the amount,
/// because notifications can be read on the lock screen.
List<Reminder> upcomingReminders(
  Iterable<Bill> bills,
  Iterable<Wish> wishes,
  ReminderSettings settings,
  DateTime now,
) {
  if (!settings.enabled) {
    bills = const [];
    wishes = const [];
  }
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
    if (wish.reviewOn case final day?) {
      final at = timeOn(day.year, day.month, day.day);
      if (at.isAfter(now)) {
        reminders.add(Reminder.review(at, 'Was ${wish.name} worth it?'));
      }
    }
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
  if (settings.cashReview) {
    final wait = (settings.reviewDay - now.weekday) % 7;
    // One more, in case today's time has passed.
    for (var week = 0; week <= reviewWeeks; week++) {
      final at = timeOn(now.year, now.month, now.day + wait + 7 * week);
      if (at.isAfter(now)) reminders.add(Reminder.cashReview(at));
    }
  }
  reminders.sort((a, b) => a.at.compareTo(b.at));
  return reminders.take(maxReminders).toList();
}
