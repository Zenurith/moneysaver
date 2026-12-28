import '../../../models/finance.dart';

class SavingsGoal {
  final String id, name;
  final int target, saved;
  final DateTime? targetDate;

  /// The wishlist item it is for, whose price is the target.
  final String? wishId;
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.target,
    this.saved = 0,
    this.targetDate,
    this.wishId,
  });

  bool get reached => saved >= target;

  /// Zero once the goal is reached.
  int get left => reached ? 0 : target - saved;

  bool isLate(DateTime today) =>
      !reached && (targetDate?.isBefore(today) ?? false);

  /// What to save each month, this one included, to finish on time. Null when
  /// there is no date, the date has passed or the goal is reached.
  int? monthlyAmount(DateTime today) {
    final date = targetDate;
    if (date == null || reached || isLate(today)) return null;
    final months = (date.year - today.year) * 12 + date.month - today.month + 1;
    // Rounded up, so the last month never falls short.
    return (left + months - 1) ~/ months;
  }
}

class SavingsGoalDraft {
  final String name;
  final int target;
  final DateTime? targetDate;
  const SavingsGoalDraft({
    required this.name,
    required this.target,
    this.targetDate,
  });
}

/// The names are stored in the database.
enum SavingsType { deposit, withdrawal }

class SavingsEntry {
  final String id;
  final SavingsType type;
  final int amount;
  final DateTime date;
  const SavingsEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
  });
}

class SavingsEntryDraft {
  final String goalId;
  final SavingsType type;
  final int amount;
  final DateTime date;
  const SavingsEntryDraft({
    required this.goalId,
    required this.type,
    required this.amount,
    required this.date,
  });
}

abstract final class SavingsInputRules {
  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    return length < 1 || length > 60 ? 'Enter a name up to 60 letters' : null;
  }

  static String? amount(String? value) => minorUnits(value ?? '') == null
      ? 'Enter an amount above zero, like 500'
      : null;
}
