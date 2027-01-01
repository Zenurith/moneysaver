import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../features/money_accounts/presenter/money_account_presenter.dart';
import '../models/finance.dart';
import 'updated_line.dart';

/// Opens the money accounts and adds up their balances.
class MoneyAccountsCard extends StatelessWidget {
  final MoneyAccountState state;
  final String currency;
  final DateTime today;
  final VoidCallback onTap;
  const MoneyAccountsCard({
    super.key,
    required this.state,
    required this.currency,
    required this.today,
    required this.onTap,
  });

  String _message(BuildContext context) {
    final accounts = state.accounts;
    if (accounts == null) {
      return state.loadError == null
          ? 'Loading…'
          : 'Could not load. Tap to try again.';
    }
    if (accounts.isEmpty) return 'Add your bank, cash or e-wallet';
    return [
      '${money(state.total, currency)} in ${accounts.length} '
          '${accounts.length == 1 ? 'account' : 'accounts'}',
      if (state.updatedAt case final at? when state.stale)
        updatedLabel(context, at, today),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(AppIcons.walletFill),
      title: const Text('Money accounts'),
      subtitle: Text(_message(context)),
      trailing: const Icon(AppIcons.caretRight),
      onTap: onTap,
    ),
  );
}
