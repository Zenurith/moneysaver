import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/savings/model/savings_goal.dart';

void main() {
  final today = DateTime(2026, 12, 24);
  SavingsGoal goal({int saved = 0, DateTime? date}) => SavingsGoal(
    id: 'g',
    name: 'Trip',
    target: 10000,
    saved: saved,
    targetDate: date,
  );

  test('counts what is left, never below zero', () {
    expect(goal(saved: 2500).left, 7500);
    expect(goal(saved: 10000).reached, isTrue);
    expect(goal(saved: 12000).left, 0);
  });

  test('plans months across a new year, rounding up', () {
    expect(goal(date: DateTime(2026, 12, 31)).monthlyAmount(today), 10000);
    expect(goal(date: DateTime(2027, 2)).monthlyAmount(today), 3334);
  });

  test('has no plan without a date, when late or when reached', () {
    expect(goal().monthlyAmount(today), isNull);
    final past = DateTime(2026, 12, 23);
    expect(goal(date: past).monthlyAmount(today), isNull);
    expect(goal(date: past).isLate(today), isTrue);
    expect(goal(date: past, saved: 10000).isLate(today), isFalse);
    expect(goal(date: today).isLate(today), isFalse);
    expect(
      goal(date: DateTime(2027), saved: 10000).monthlyAmount(today),
      isNull,
    );
  });

  test('validates names and amounts', () {
    expect(SavingsInputRules.name('  '), isNotNull);
    expect(SavingsInputRules.name('a' * 61), isNotNull);
    expect(SavingsInputRules.name('Trip'), isNull);
    expect(SavingsInputRules.amount('0'), isNotNull);
    expect(SavingsInputRules.amount('12.50'), isNull);
  });
}
