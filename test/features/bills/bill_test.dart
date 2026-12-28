import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/bills/model/bill.dart';

void main() {
  final today = DateTime(2026, 12, 28);
  Bill bill({
    DateTime? due,
    int amount = 1200,
    BillRepeat repeat = BillRepeat.none,
  }) => Bill(
    id: 'b',
    name: 'Rent',
    categoryId: 'bills',
    amount: amount,
    repeat: repeat,
    dueDate: due,
  );

  test('status changes at the edges of the week, across a new year', () {
    BillStatus on(DateTime? due) => bill(due: due).status(today);
    expect(on(DateTime(2026, 12, 27)), BillStatus.overdue);
    expect(on(today), BillStatus.dueSoon);
    expect(on(DateTime(2027, 1, 4)), BillStatus.dueSoon);
    expect(on(DateTime(2027, 1, 5)), BillStatus.later);
    expect(on(null), BillStatus.paid);
  });

  test('adds up an average month', () {
    expect(monthlyCommitment([]), 0);
    expect(
      monthlyCommitment([
        bill(due: today, repeat: BillRepeat.weekly), // 5,200 a month
        bill(due: today, repeat: BillRepeat.monthly), // 1,200
        bill(due: today, repeat: BillRepeat.yearly), // 100
        bill(due: today, amount: 99999),
      ]),
      6500,
    );
    expect(
      monthlyCommitment([
        bill(due: today, amount: 6, repeat: BillRepeat.yearly),
      ]),
      1,
    );
  });

  test('counts every time a bill is due before a day', () {
    int due(BillRepeat repeat, DateTime? date, [DateTime? end]) =>
        billsDueBefore([
          Bill(
            id: 'b',
            name: 'b',
            categoryId: 'c',
            amount: 100,
            repeat: repeat,
            dueDate: date,
          ),
        ], end ?? DateTime(2027));
    expect(due(BillRepeat.monthly, DateTime(2026, 12, 31)), 100);
    expect(due(BillRepeat.monthly, DateTime(2027)), 0);
    expect(due(BillRepeat.none, DateTime(2026, 11, 3)), 100);
    expect(due(BillRepeat.none, null), 0);
    expect(due(BillRepeat.weekly, DateTime(2026, 12, 17)), 300);
    expect(
      due(BillRepeat.monthly, DateTime(2026, 11, 28)),
      200,
      reason: 'a month behind is owed twice',
    );
    expect(
      due(BillRepeat.monthly, DateTime(2027, 1, 31), DateTime(2027, 3)),
      200,
      reason: 'the 31st falls on the last day of February',
    );
    expect(
      due(BillRepeat.yearly, DateTime(2028, 2, 29), DateTime(2029, 3)),
      200,
    );
  });

  test('an ended bill costs nothing and is not the same as a paid one', () {
    Bill without(BillRepeat repeat) => Bill(
      id: 'b',
      name: 'b',
      categoryId: 'c',
      amount: 1200,
      repeat: repeat,
      dueDate: null,
    );
    final today = DateTime(2026, 12, 24);
    expect(without(BillRepeat.monthly).status(today), BillStatus.ended);
    expect(without(BillRepeat.none).status(today), BillStatus.paid);
    expect(monthlyCommitment([without(BillRepeat.monthly)]), 0);
  });
}
