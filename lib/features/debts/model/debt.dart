import 'dart:math';

import '../../../models/finance.dart';

/// The names are stored in the database.
enum DebtKind {
  loan('Loan'),
  card('Credit card'),
  instalments('Buy now, pay later'),
  person('Owed to a person');

  final String label;
  const DebtKind(this.label);

  /// Whether interest can be added to what is left. The others have none.
  bool get canHaveRate => this == loan || this == card;
}

class Debt {
  final String id, name;
  final DebtKind kind;

  /// Minor units. Zero once it is paid off.
  final int owed;

  /// The estimated interest added since the amount was entered, in minor units.
  /// It is part of [owed].
  final int interest;

  /// What was owed when the user last entered it, and when that was. Payments
  /// and interest since then have changed it to [owed].
  final int enteredOwed;
  final DateTime enteredAt;

  /// The user's day when they entered it. Payments made before that day are
  /// already part of [enteredOwed].
  final DateTime enteredOn;

  /// What was owed when the debt was added.
  final int startedOwed;

  /// Everything paid since then, in minor units. With interest, less than this
  /// comes off the debt.
  final int paid;

  /// Interest per year on what is left, in hundredths of a percent: 450 is
  /// 4.5%. Zero for a loan means the instalments already include it.
  final int rate;

  /// Set by the linked bill while that is monthly. Null when nothing regular is
  /// paid, which is only possible for a person.
  final int? monthlyPayment;

  /// The bill whose payments lower what is owed.
  final String? billId;
  const Debt({
    required this.id,
    required this.name,
    required this.kind,
    required this.owed,
    this.interest = 0,
    required this.enteredOwed,
    required this.enteredAt,
    required this.enteredOn,
    required this.startedOwed,
    this.paid = 0,
    required this.rate,
    required this.monthlyPayment,
    this.billId,
  });

  bool get paidOff => owed == 0;

  /// How much lower the debt is than when it was added. Below zero when it has
  /// grown.
  int get cleared => startedOwed - owed;

  /// The share of [startedOwed] that is cleared, from 0 to 1. Null when there
  /// is no progress to show, because the debt has grown.
  double? get progress =>
      startedOwed == 0 || cleared < 0 ? null : cleared / startedOwed;

  /// Whether [owed] is an estimate, because interest is added to it.
  bool get estimated => (rate > 0 || interest > 0) && !paidOff;
  bool get interestIncluded => kind == DebtKind.loan && rate == 0;

  /// Whether the monthly payment does not even cover the interest.
  bool get neverEnds => switch (monthlyPayment) {
    final payment? => !paidOff && payment <= monthlyInterest(owed, rate),
    null => false,
  };

  /// Whether [payment] was recorded before the user entered what is owed.
  bool isEarlier(DebtPayment payment) => !payment.recordedAt.isAfter(enteredAt);

  /// Whether [payment] lowers what is owed.
  bool counts(DebtPayment payment) =>
      !isEarlier(payment) && !payment.paidOn.isBefore(enteredOn);
}

class DebtDraft {
  final String name;
  final DebtKind kind;
  final int owed, rate;
  final int? monthlyPayment;
  final String? billId;
  const DebtDraft({
    required this.name,
    required this.kind,
    required this.owed,
    required this.rate,
    required this.monthlyPayment,
    this.billId,
  });
}

/// A monthly bill to add together with a debt. It gets the debt's name and
/// monthly payment.
class NewDebtBill {
  final String categoryId;
  final DateTime dueDate;
  const NewDebtBill({required this.categoryId, required this.dueDate});
}

class DebtPayment {
  final String id, categoryId;
  final int amount;
  final DateTime paidOn, recordedAt;

  /// Whether it was made by paying a bill.
  final bool fromBill;

  /// That bill, until it is deleted. Null for an extra payment.
  final String? billId;
  const DebtPayment({
    required this.id,
    required this.categoryId,
    required this.amount,
    required this.paidOn,
    required this.recordedAt,
    this.fromBill = false,
    this.billId,
  });

  /// Whether it can be undone. Of [all] payments, newest first, only the latest
  /// of each bill can, so the bill's due dates go back in order.
  bool canUndo(Iterable<DebtPayment> all) =>
      billId == null ||
      all.firstWhere((payment) => payment.billId == billId).id == id;
}

/// A twelfth of the yearly interest, rounded to the nearest unit.
int monthlyInterest(int owed, int rate) => (owed * rate + 60000) ~/ 120000;

/// Paying every debt its monthly payment, with an extra amount for one debt at
/// a time. When a debt ends, the extra moves to the next one. Its own payment
/// stays with the user, unless finished payments move on too. The plan never
/// costs more each month than all payments now and the extra.
///
/// Debts without a monthly payment are left out.
class DebtPlan {
  static const maxMonths = 600;

  /// Keeps a debt that only grows from getting too large to calculate with.
  static const _tooMuch = 1 << 48;

  /// The number of months until each debt ends, by its id.
  final Map<String, int> endsAfter;

  /// The debts that do not end within 50 years.
  final List<Debt> endless;

  /// All interest added until the end, in minor units. Means nothing while
  /// there are [endless] debts.
  final int interest;
  const DebtPlan._(this.endsAfter, this.endless, this.interest);

  /// Null when there is a debt that does not end.
  int? get months =>
      endless.isEmpty ? endsAfter.values.fold<int>(0, max) : null;

  /// The debts in the plan, in the order they get the extra: the one with the
  /// id [first], then the highest interest, then the smallest.
  static List<Debt> order(Iterable<Debt> debts, {String? first}) =>
      [
        for (final debt in debts)
          if (!debt.paidOff && debt.monthlyPayment != null) debt,
      ]..sort((a, b) {
        if (a.id == first) return b.id == first ? 0 : -1;
        if (b.id == first) return 1;
        final byRate = b.rate.compareTo(a.rate);
        return byRate != 0 ? byRate : a.owed.compareTo(b.owed);
      });

  /// With [moveFinished], the payment of a finished debt goes to the others from
  /// the month after, in the same order as the extra.
  factory DebtPlan(
    Iterable<Debt> debts, {
    int extra = 0,
    bool moveFinished = false,
    String? first,
  }) {
    final sorted = order(debts, first: first);
    final left = [for (final debt in sorted) debt.owed];
    final endsAfter = <String, int>{};
    var interest = 0;
    for (
      var month = 1;
      month <= maxMonths && endsAfter.length < sorted.length;
      month++
    ) {
      for (final (i, debt) in sorted.indexed) {
        final added = monthlyInterest(left[i], debt.rate);
        interest += added;
        left[i] = min(left[i] + added, _tooMuch);
        left[i] -= min(left[i], debt.monthlyPayment!);
      }
      var available = extra;
      if (moveFinished) {
        for (final debt in sorted) {
          // Those that end this month are not in here yet.
          if (endsAfter.containsKey(debt.id)) available += debt.monthlyPayment!;
        }
      }
      for (final (i, debt) in sorted.indexed) {
        final paid = min(available, left[i]);
        left[i] -= paid;
        available -= paid;
        if (left[i] == 0) endsAfter.putIfAbsent(debt.id, () => month);
      }
    }
    return DebtPlan._(
      Map.unmodifiable(endsAfter),
      List.unmodifiable([
        for (final debt in sorted)
          if (!endsAfter.containsKey(debt.id)) debt,
      ]),
      interest,
    );
  }

  /// The smallest monthly payment that ends [debt] within 50 years, rounded up
  /// to a whole ringgit or dollar.
  static int neededPayment(Debt debt) {
    bool ends(int payment) {
      var left = debt.owed;
      for (var month = 0; month < maxMonths && left > 0; month++) {
        left += monthlyInterest(left, debt.rate);
        if (left > _tooMuch) return false;
        left -= min(left, payment);
      }
      return left == 0;
    }

    var low = 1, high = debt.owed + monthlyInterest(debt.owed, debt.rate);
    while (low < high) {
      final middle = (low + high) ~/ 2;
      ends(middle) ? high = middle : low = middle + 1;
    }
    return (low + 99) ~/ 100 * 100;
  }
}

abstract final class DebtInputRules {
  static const _maxAmount = 100000000000, _maxInstalments = 360;

  /// Like [minorUnits], but zero is allowed too.
  static int? units(String input) =>
      RegExp(r'^0+(\.0{1,2})?$').hasMatch(input.trim()) ? 0 : minorUnits(input);

  /// Hundredths of a percent: `4.5` gives `450`. Null above 100.
  static int? rateOf(String input) {
    final rate = units(input);
    return rate == null || rate > 10000 ? null : rate;
  }

  /// How many instalments are left, or null.
  static int? countOf(String input) {
    final count = int.tryParse(input.trim());
    return count == null || count < 1 || count > _maxInstalments ? null : count;
  }

  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    return length < 1 || length > 60 ? 'Enter a name up to 60 letters' : null;
  }

  static String? owed(String? value) =>
      units(value ?? '') == null ? 'Enter an amount like 5000, or 0' : null;

  static String? rate(String? value) => rateOf(value ?? '') == null
      ? 'Enter a percentage from 0 to 100, like 18'
      : null;

  /// For a loan with interest on what is left.
  static String? loanRate(String? value) =>
      rate(value) ??
      (rateOf(value!) == 0
          ? 'Enter a rate above 0, or choose “Already included”'
          : null);

  static String? count(String? value) => countOf(value ?? '') == null
      ? 'Enter a number from 1 to $_maxInstalments'
      : null;

  static String? payment(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 500'
      : null;

  static String? optionalPayment(String? value) =>
      (value ?? '').trim().isEmpty || minorUnits(value!) != null
      ? null
      : 'Enter an amount, or leave this empty';

  static String? categoryId(String? value) =>
      (value ?? '').isEmpty ? 'Choose a category' : null;

  /// An extra payment must not be older than the amount owed.
  static String? extraPaidOn(Debt debt, DateTime paidOn) =>
      paidOn.isBefore(debt.enteredOn)
      ? 'You entered the balance on ${dayLabel(debt.enteredOn)}, so an earlier '
            'payment is already part of it. Choose that day or later.'
      : null;

  /// Empty means nothing extra.
  static String? extra(String value) =>
      value.trim().isEmpty || units(value) != null
      ? null
      : 'Enter an amount like 100';

  static String? amountOwed(int owed) => owed < 0 || owed > _maxAmount
      ? 'Enter an amount up to 1,000,000,000.00'
      : null;

  static String? draft(DebtDraft draft) {
    final payment = draft.monthlyPayment;
    return name(draft.name) ??
        amountOwed(draft.owed) ??
        (draft.rate < 0 || draft.rate > 10000
            ? 'Enter a percentage from 0 to 100, like 18'
            : payment == null
            ? draft.kind == DebtKind.person
                  ? null
                  : 'Enter a monthly payment'
            : payment <= 0 || payment > _maxAmount
            ? 'Enter a monthly payment above zero'
            : null);
  }
}
