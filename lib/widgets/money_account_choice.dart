import 'package:material_ui/material_ui.dart';

import '../features/money_accounts/model/money_account.dart';
import 'choice_pill.dart';

IconData moneyAccountIcon(MoneyAccountKind kind) => switch (kind) {
  MoneyAccountKind.bank => Icons.account_balance_rounded,
  MoneyAccountKind.cash => Icons.payments_rounded,
  MoneyAccountKind.ewallet => Icons.phone_android_rounded,
};

/// The user's money accounts as buttons.
class MoneyAccountChoice extends StatelessWidget {
  final String label;
  final List<MoneyAccount> accounts;
  final String? selected;
  final ValueChanged<String?> onChanged;

  /// Also offers "No account", which gives null.
  final bool optional;
  const MoneyAccountChoice({
    super.key,
    this.label = 'Account',
    required this.accounts,
    required this.selected,
    required this.onChanged,
    this.optional = false,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final account in accounts)
            ChoicePill(
              label: account.name,
              icon: moneyAccountIcon(account.kind),
              selected: selected == account.id,
              onTap: () => onChanged(account.id),
            ),
          if (optional)
            ChoicePill(
              label: 'No account',
              selected: selected == null,
              onTap: () => onChanged(null),
            ),
        ],
      ),
    ],
  );
}
