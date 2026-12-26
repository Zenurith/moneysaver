import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';

void main() {
  MoneyAccount account(String id) => MoneyAccount(
    id: id,
    name: id,
    kind: MoneyAccountKind.cash,
    opening: 0,
    balance: 0,
  );

  test('an account can start empty, but not below zero', () {
    int? units(String text) => MoneyAccountInputRules.openingUnits(text);
    expect(units('0'), 0);
    expect(units(' 0.00 '), 0);
    expect(units('250.5'), 25050);
    for (final text in ['', '-5', '0.001', 'abc']) {
      expect(units(text), isNull, reason: text);
      expect(MoneyAccountInputRules.opening(text), isNotNull);
    }
  });

  test('a transfer needs two different accounts', () {
    expect(MoneyAccountInputRules.transfer('a', null), contains('both'));
    expect(MoneyAccountInputRules.transfer(null, 'a'), contains('both'));
    expect(MoneyAccountInputRules.transfer('a', 'a'), contains('different'));
    expect(MoneyAccountInputRules.transfer('a', 'b'), isNull);
  });

  test('suggests the last used account, or the only one', () {
    final two = [account('a'), account('b')];
    expect(suggestedMoneyAccount(two, 'b'), 'b');
    expect(suggestedMoneyAccount(two, null), isNull);
    expect(suggestedMoneyAccount(two, 'deleted'), isNull);
    expect(suggestedMoneyAccount([account('a')], 'deleted'), 'a');
    expect(suggestedMoneyAccount(const [], 'a'), isNull);
  });
}
