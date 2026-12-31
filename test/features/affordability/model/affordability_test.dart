import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/affordability/model/affordability.dart';
import 'package:pratical/models/finance.dart';

void main() {
  Affordability check({
    int income = 500000,
    int livingCosts = 0,
    int repayments = 0,
    int instalment = 1,
    int? debt,
    int? loan,
  }) => Affordability(
    AffordabilityDraft(
      income: income,
      livingCosts: livingCosts,
      repayments: repayments,
      instalment: instalment,
      debt: debt,
      loan: loan,
    ),
  );

  test('works out the figures now and with the instalment', () {
    final result = check(
      income: 450000,
      livingCosts: 100000,
      repayments: 80000,
      instalment: 50000,
      debt: 1000000,
      loan: 1700000,
    );
    expect(result.now.repaymentShare, 177);
    expect(result.after.repaymentShare, 288);
    expect(result.now.left, 270000);
    expect(result.after.left, 220000);
    expect(result.after.leftShare, 488);
    expect(result.now.debtShare, 185);
    expect(result.after.debtShare, 500);
    expect(result.risk, RiskLevel.low);
  });

  test('changes level exactly at 40% and 60%', () {
    RiskLevel at(int instalment) => check(instalment: instalment).risk;
    expect(at(199999), RiskLevel.low);
    expect(at(200000), RiskLevel.moderate);
    expect(at(299999), RiskLevel.moderate);
    expect(at(300000), RiskLevel.high);
  });

  test('never shows a limit that is not reached', () {
    expect(check(instalment: 199999).after.repaymentShare, 399);
  });

  test('is high risk when the month does not add up', () {
    expect(check(livingCosts: 490000, instalment: 10000).risk, RiskLevel.low);
    final short = check(livingCosts: 490000, instalment: 10001);
    expect(short.after.left, -1);
    expect(short.after.leftShare, -1);
    expect(short.risk, RiskLevel.high);
  });

  test('leaves out the debt ratio when a debt is not known', () {
    final unknown = check(repayments: 100, loan: 500);
    expect(unknown.now.debtShare, isNull);
    expect(unknown.after.debtShare, isNull);
    final noLoans = check(loan: 6000000);
    expect(noLoans.now.debtShare, 0);
    expect(noLoans.after.debtShare, 1000);
    expect(check(debt: 100).after.debtShare, isNull);
  });

  test('checks what is typed', () {
    expect(minorUnitsOrZero('0'), 0);
    expect(minorUnitsOrZero('0.00'), 0);
    expect(minorUnitsOrZero('15.50'), 1550);
    expect(minorUnitsOrZero('-5'), isNull);
    expect(AffordabilityRules.aboveZero('0'), isNotNull);
    expect(AffordabilityRules.aboveZero('1'), isNull);
    expect(AffordabilityRules.zeroOrMore(''), isNotNull);
    expect(AffordabilityRules.zeroOrMore('0'), isNull);
    expect(AffordabilityRules.optional(' '), isNull);
    expect(AffordabilityRules.optional('abc'), isNotNull);
  });
}
