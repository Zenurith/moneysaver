import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../widgets/money_account_choice.dart';

/// The account to preselect for something new.
String? suggestedAccount(AppPresenters presenters) => suggestedMoneyAccount(
  presenters.moneyAccounts.state.accounts ?? const [],
  presenters.recentChoices.state.moneyAccountId,
);

/// Asks which money account was used. Takes no room for people without any.
class MoneyAccountField extends StatelessWidget {
  final AppPresenters presenters;
  final String? selected;
  final ValueChanged<String?> onChanged;
  const MoneyAccountField({
    super.key,
    required this.presenters,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.moneyAccounts,
    builder: (context, state) {
      final accounts = state.accounts ?? const [];
      if (accounts.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: MoneyAccountChoice(
          accounts: accounts,
          selected: selected,
          onChanged: onChanged,
          optional: true,
        ),
      );
    },
  );
}
