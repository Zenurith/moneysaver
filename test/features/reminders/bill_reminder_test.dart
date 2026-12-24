import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/bills/model/bill.dart';
import 'package:pratical/features/reminders/model/bill_reminder.dart';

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
    final reminders = billReminders(
      [bill('Rent', DateTime(2027, 1, 2))],
      on,
      now,
    );
    expect(reminders.take(3), [
      BillReminder(DateTime(2027, 1, 1, 9, 30), 'Rent is due tomorrow'),
      BillReminder(DateTime(2027, 1, 2, 9, 30), 'Rent is due today'),
      BillReminder(DateTime(2027, 1, 3, 9, 30), 'Rent is overdue'),
    ]);
  });

  test('skips times that have passed, and paid bills', () {
    final reminders = billReminders(
      [bill('Next', DateTime(2027)), bill('Paid', null)],
      on,
      now,
    );
    expect(reminders.first.title, 'Next is due today');
    expect(reminders.first.at, DateTime(2027, 1, 1, 9, 30));
    expect(reminders.any((r) => r.title.startsWith('Paid')), isFalse);
  });

  test('overdue bills share one reminder a day', () {
    final reminders = billReminders(
      [
        bill('Rent', DateTime(2026, 12, 1)),
        bill('Phone', DateTime(2026, 12, 31)),
      ],
      on,
      DateTime(2026, 12, 31, 9),
    );
    expect(reminders.where((r) => r.at.isBefore(DateTime(2027))), [
      BillReminder(DateTime(2026, 12, 31, 9, 30), 'Phone is due today'),
      BillReminder(DateTime(2026, 12, 31, 9, 30), 'Rent is overdue'),
    ]);
    final later = reminders.skip(2);
    expect(later, hasLength(overdueDays));
    expect({for (final r in later) r.title}, {'2 bills are overdue'});
    expect({for (final r in later) r.at}, hasLength(overdueDays));
    expect(later.last.at, DateTime(2027, 1, 30, 9, 30));
  });

  test('sends nothing when off', () {
    expect(
      billReminders(
        [bill('Rent', DateTime(2027, 2))],
        const ReminderSettings(),
        now,
      ),
      isEmpty,
    );
  });

  test('keeps the earliest when there are too many', () {
    final reminders = billReminders(
      [for (var i = 50; i > 0; i--) bill('$i', DateTime(2027, 1, 5 + i))],
      on,
      now,
    );
    expect(reminders, hasLength(maxReminders));
    expect(reminders.first.title, '1 is due tomorrow');
  });
}
