import '../../../models/finance.dart';

enum RiskLevel { low, moderate, high }

/// Monthly amounts and debts in minor units. All are zero or more, and
/// [income] and [instalment] are above zero.
class AffordabilityDraft {
  final int income, livingCosts, repayments, instalment;

  /// What is still owed on current loans, or null when not given.
  final int? debt;

  /// How much the new loan is for, or null when not given.
  final int? loan;
  const AffordabilityDraft({
    required this.income,
    required this.livingCosts,
    required this.repayments,
    required this.instalment,
    this.debt,
    this.loan,
  });
}

/// The user's position at one moment: now, or with the new instalment.
class Standing {
  /// Share of income that goes to loan repayments (DSR), in tenths of a
  /// percent. Rounded down, so it never shows a limit that is not reached.
  final int repaymentShare;

  /// Total debt against a year of income (DTI), in tenths of a percent. Null
  /// when the debt is not known.
  final int? debtShare;

  /// Income after repayments and living costs (NDI), in minor units. Negative
  /// when it does not cover them.
  final int left;

  /// [left] as a share of income, in tenths of a percent, rounded down.
  final int leftShare;

  const Standing._(
    this.repaymentShare,
    this.debtShare,
    this.left,
    this.leftShare,
  );

  factory Standing._of({
    required int income,
    required int livingCosts,
    required int repayments,
    required int? debt,
  }) {
    final left = income - repayments - livingCosts;
    return Standing._(
      repayments * 1000 ~/ income,
      debt == null ? null : debt * 1000 ~/ (income * 12),
      left,
      (left * 1000 / income).floor(),
    );
  }

  RiskLevel get risk => left < 0 || repaymentShare >= Affordability.highFrom
      ? RiskLevel.high
      : repaymentShare >= Affordability.moderateFrom
      ? RiskLevel.moderate
      : RiskLevel.low;
}

/// Whether a new monthly instalment fits the user's income.
class Affordability {
  /// Limits of [Standing.repaymentShare], in tenths of a percent.
  static const moderateFrom = 400, highFrom = 600;

  final Standing now, after;
  const Affordability._(this.now, this.after);

  factory Affordability(AffordabilityDraft draft) {
    // Without repayments, leaving the debt out means there is none.
    final debt = draft.debt ?? (draft.repayments == 0 ? 0 : null);
    final loan = draft.loan;
    return Affordability._(
      Standing._of(
        income: draft.income,
        livingCosts: draft.livingCosts,
        repayments: draft.repayments,
        debt: debt,
      ),
      Standing._of(
        income: draft.income,
        livingCosts: draft.livingCosts,
        repayments: draft.repayments + draft.instalment,
        debt: debt == null || loan == null ? null : debt + loan,
      ),
    );
  }

  RiskLevel get risk => after.risk;
}

abstract final class AffordabilityRules {
  /// Like [minorUnits], but also accepts zero.
  static int? parse(String input) =>
      RegExp(r'^0+(\.0{1,2})?$').hasMatch(input.trim()) ? 0 : minorUnits(input);

  static String? aboveZero(String? input) =>
      minorUnits(input ?? '') == null ? 'Enter an amount above zero' : null;

  static String? zeroOrMore(String? input) =>
      parse(input ?? '') == null ? 'Enter an amount, or 0' : null;

  static String? optional(String? input) =>
      (input ?? '').trim().isEmpty || parse(input!) != null
      ? null
      : 'Enter an amount, or leave this empty';

  static String? draft(AffordabilityDraft draft) =>
      draft.income <= 0 || draft.instalment <= 0
      ? 'Enter an income and an instalment above zero'
      : [
          draft.livingCosts,
          draft.repayments,
          draft.debt ?? 0,
          draft.loan ?? 0,
        ].any((amount) => amount < 0)
      ? 'Amounts cannot be negative'
      : null;
}
