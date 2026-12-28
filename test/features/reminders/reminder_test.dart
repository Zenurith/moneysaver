import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

void main() {
  const on = ReminderSettings(enabled: true, minuteOfDay: 9 * 60 + 30);
  final now = DateTime(2026, 12, 31, 9, 30);
  Bill bill(String name, DateTime? due) => Bill(
    id: name,
    name: name,
    categoryId: 'c',
    amount: 5000,
    repeat: BillRepeat.none,
    dueDate: due,
  );

  test('reminds the day before and on the day, across a new year', () {
    final reminders = upcomingReminders(
      [bill('Rent', DateTime(2027, 1, 2))],
      const [],
      on,
      now,
    );
    expect(reminders.take(3), [
      Reminder.bill(DateTime(2027, 1, 1, 9, 30), 'Rent is due tomorrow'),
      Reminder.bill(DateTime(2027, 1, 2, 9, 30), 'Rent is due today'),
      Reminder.bill(DateTime(2027, 1, 3, 9, 30), 'Rent is overdue'),
    ]);
  });

  test('skips times that have passed, and paid bills', () {
    final reminders = upcomingReminders(
      [bill('Next', DateTime(2027)), bill('Paid', null)],
      const [],
      on,
      now,
    );
    expect(reminders.first.title, 'Next is due today');
    expect(reminders.first.at, DateTime(2027, 1, 1, 9, 30));
    expect(reminders.any((r) => r.title.startsWith('Paid')), isFalse);
  });

  test('overdue bills share one reminder a day', () {
    final reminders = upcomingReminders(
      [
        bill('Rent', DateTime(2026, 12, 1)),
        bill('Phone', DateTime(2026, 12, 31)),
      ],
      const [],
      on,
      DateTime(2026, 12, 31, 9),
    );
    expect(reminders.where((r) => r.at.isBefore(DateTime(2027))), [
      Reminder.bill(DateTime(2026, 12, 31, 9, 30), 'Phone is due today'),
      Reminder.bill(DateTime(2026, 12, 31, 9, 30), 'Rent is overdue'),
    ]);
    final later = reminders.skip(2);
    expect(later, hasLength(overdueDays));
    expect({for (final r in later) r.title}, {'2 bills are overdue'});
    expect({for (final r in later) r.at}, hasLength(overdueDays));
    expect(later.last.at, DateTime(2027, 1, 30, 9, 30));
  });

  test('sends nothing when off', () {
    expect(
      upcomingReminders(
        [bill('Rent', DateTime(2027, 2))],
        const [],
        const ReminderSettings(),
        now,
      ),
      isEmpty,
    );
  });

  test('reviews cash once a week, without the bills', () {
    // Now is a Thursday.
    List<Reminder> review(int day, DateTime now) => upcomingReminders(
      [bill('Rent', DateTime(2027, 1, 2))],
      const [],
      ReminderSettings(
        cashReview: true,
        reviewDay: day,
        minuteOfDay: 9 * 60 + 30,
      ),
      now,
    );
    final sunday = review(DateTime.sunday, now);
    expect(sunday.take(2), [
      Reminder.cashReview(DateTime(2027, 1, 3, 9, 30)),
      Reminder.cashReview(DateTime(2027, 1, 10, 9, 30)),
    ]);
    expect(sunday.length, greaterThanOrEqualTo(reviewWeeks));
    expect(
      review(DateTime.thursday, now).first.at,
      DateTime(2027, 1, 7, 9, 30),
      reason: 'the time has just passed today',
    );
    expect(
      review(DateTime.thursday, DateTime(2026, 12, 31, 9)).first.at,
      DateTime(2026, 12, 31, 9, 30),
    );
    expect(
      review(DateTime.wednesday, now).first.at,
      DateTime(2027, 1, 6, 9, 30),
    );
  });

  test('keeps the earliest when there are too many', () {
    final reminders = upcomingReminders(
      [for (var i = 50; i > 0; i--) bill('$i', DateTime(2027, 1, 5 + i))],
      const [],
      on,
      now,
    );
    expect(reminders, hasLength(maxReminders));
    expect(reminders.first.title, '1 is due tomorrow');
  });

  test('reminds once when a wait is over, unless already decided', () {
    Wish wish(String name, DateTime addedOn, [WishStatus? status]) => Wish(
      id: name,
      name: name,
      price: 100,
      kind: WishKind.want,
      addedOn: addedOn,
      waitDays: 3,
      status: status ?? WishStatus.waiting,
    );
    Wish bought(String name, DateTime on, [WishWorth? worth]) => Wish(
      id: name,
      name: name,
      price: 100,
      kind: WishKind.want,
      addedOn: on,
      waitDays: 3,
      status: WishStatus.bought,
      boughtOn: on,
      worth: worth,
    );
    expect(
      upcomingReminders(
        const [],
        [
          wish('Chair', DateTime(2026, 12, 30)),
          // Ready today, at a time that has just passed.
          wish('Lamp', DateTime(2026, 12, 28)),
          wish('Phone', DateTime(2026, 12, 30), WishStatus.skipped),
          bought('Sofa', DateTime(2026, 12, 18)),
          // Its day is over, and this one has an answer.
          bought('Rug', DateTime(2026, 12, 16)),
          bought('Bed', DateTime(2026, 12, 18), WishWorth.yes),
        ],
        on,
        now,
      ),
      [
        Reminder.review(DateTime(2027, 1, 1, 9, 30), 'Was Sofa worth it?'),
        Reminder.wish(
          DateTime(2027, 1, 2, 9, 30),
          'Your wait for Chair is over',
        ),
      ],
    );
  });
}
