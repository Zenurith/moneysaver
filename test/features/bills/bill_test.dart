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
        bill(repeat: BillRepeat.weekly), // 5,200 a month
        bill(repeat: BillRepeat.monthly), // 1,200
        bill(repeat: BillRepeat.yearly), // 100
        bill(amount: 99999),
      ]),
      6500,
    );
    expect(monthlyCommitment([bill(amount: 6, repeat: BillRepeat.yearly)]), 1);
  });
}
