import 'dart:math';

import '../../../models/finance.dart';

/// The names are stored in the database.
enum BillRepeat {
  none('Does not repeat'),
  weekly('Every week'),
  monthly('Every month'),
  yearly('Every year');

  final String label;
  const BillRepeat(this.label);
}

enum BillStatus { overdue, dueSoon, later, paid, ended }

class Bill {
  final String id, name, categoryId;
  final int amount;
  final BillRepeat repeat;

  /// Null once a bill that does not repeat is paid, or a repeating one ended.
  final DateTime? dueDate;

  /// When it was added. Only used to find the newest bill.
  final DateTime? addedAt;
  const Bill({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.amount,
    required this.repeat,
    required this.dueDate,
    this.addedAt,
  });

  /// Whether the user ended a repeating bill. A due date starts it again.
  bool get ended => dueDate == null && repeat != BillRepeat.none;

  /// Due soon means within the next 7 days.
  BillStatus status(DateTime today) {
    final due = dueDate;
    if (due == null) return ended ? BillStatus.ended : BillStatus.paid;
    if (due.isBefore(today)) return BillStatus.overdue;
    return due.isAfter(DateTime(today.year, today.month, today.day + 7))
        ? BillStatus.later
        : BillStatus.dueSoon;
  }
}

class BillDraft {
  final String name, categoryId;
  final int amount;
  final BillRepeat repeat;

  /// When editing, null keeps the bill's current date.
  final DateTime? dueDate;
  const BillDraft({
    required this.name,
    required this.categoryId,
    required this.amount,
    required this.repeat,
    this.dueDate,
  });
}

class BillPayment {
  final String id;

  /// The due date this payment covered.
  final DateTime dueDate;

  /// From the payment's transaction. Null if that was deleted.
  final int? amount;
  final DateTime? paidOn;
  const BillPayment({
    required this.id,
    required this.dueDate,
    this.amount,
    this.paidOn,
  });
}

/// What [bills] cost before the day [end], overdue ones included. A repeating
/// bill counts once for every time it is due.
int billsDueBefore(Iterable<Bill> bills, DateTime end) {
  var total = 0;
  for (final bill in bills) {
    final first = bill.dueDate;
    if (first == null) continue;
    DateTime inMonths(int count) {
      final lastDay = DateTime(first.year, first.month + count + 1, 0).day;
      return DateTime(first.year, first.month + count, min(first.day, lastDay));
    }

    DateTime? due = first;
    for (var i = 1; due != null && due.isBefore(end); i++) {
      total += bill.amount;
      due = switch (bill.repeat) {
        BillRepeat.none => null,
        BillRepeat.weekly => DateTime(
          first.year,
          first.month,
          first.day + 7 * i,
        ),
        BillRepeat.monthly => inMonths(i),
        BillRepeat.yearly => inMonths(12 * i),
      };
    }
  }
  return total;
}

/// What the repeating bills cost in an average month, without ended ones.
int monthlyCommitment(Iterable<Bill> bills) {
  final yearly = bills.fold(
    0,
    (sum, bill) =>
        sum +
        bill.amount *
            switch (bill.repeat) {
              _ when bill.ended => 0,
              BillRepeat.none => 0,
              BillRepeat.weekly => 52,
              BillRepeat.monthly => 12,
              BillRepeat.yearly => 1,
            },
  );
  return (yearly + 6) ~/ 12;
}

abstract final class BillInputRules {
  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    return length < 1 || length > 60 ? 'Enter a name up to 60 letters' : null;
  }

  static String? amount(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 500'
      : null;

  static String? categoryId(String? value) =>
      (value ?? '').isEmpty ? 'Choose a category' : null;
}
