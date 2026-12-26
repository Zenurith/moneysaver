import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/money_accounts/model/money_account_repository.dart';
import '../features/money_accounts/presenter/money_account_presenter.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/empty_state.dart';
import '../widgets/money_account_choice.dart';
import '../widgets/ruled_card.dart';
import '../widgets/show_problem.dart';
import 'cash_forecast_screen.dart';
import 'money_account_editor.dart';
import 'money_transfer_editor.dart';

/// Every money account with its balance, opened from the Overview.
class MoneyAccountsScreen extends StatelessWidget {
  final AppPresenters presenters;

  /// Opens the Transactions tab.
  final VoidCallback onShowTransactions;
  const MoneyAccountsScreen({
    super.key,
    required this.presenters,
    required this.onShowTransactions,
  });

  MoneyAccountPresenter get _presenter => presenters.moneyAccounts;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  Future<void> _delete(
    BuildContext context,
    String question,
    Future<bool> Function() delete,
  ) async {
    final confirmed = await confirmDelete(
      context,
      question,
      message: 'The balance will change back to match.',
    );
    if (!confirmed) return;
    final deleted = await delete();
    final error = _presenter.state.error;
    if (!deleted && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Money accounts')),
      floatingActionButton: state.accounts == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showMoneyAccountEditor(context, presenters),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add account'),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _presenter.reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Leaves room for the add button below the last row.
            padding: pagePadding(context, bottom: 96),
            children: _content(context, state),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, MoneyAccountState state) => [
    if (state.loadError case final error?)
      Row(
        children: [
          Expanded(child: Text(error)),
          TextButton(
            onPressed: _presenter.reload,
            child: const Text('Try again'),
          ),
        ],
      ),
    if (state.accounts case final accounts?)
      if (accounts.isEmpty)
        const EmptyState(
          icon: Icons.account_balance_wallet_rounded,
          title: 'No money accounts yet',
          message:
              'Add your bank, cash or e-wallet to see how much you have in '
              'each one.',
        )
      else ...[
        Text('Total', style: TextStyle(color: context.colors.mutedInk)),
        Text(
          money(state.total, _currency),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        RuledCard(
          children: [
            for (final account in accounts) _account(context, account),
          ],
        ),
        if (accounts.length > 1) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => showMoneyTransferEditor(context, presenters),
            icon: const Icon(Icons.swap_horiz_rounded),
            label: const Text('Move money'),
          ),
        ],
        const SizedBox(height: 16),
        _forecast(context),
        ..._transfers(context, state, accounts),
        ..._corrections(context, state, accounts),
      ]
    else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];

  Widget _forecast(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(Icons.insights_rounded),
      title: const Text('Cash forecast'),
      subtitle: const Text('What you may have left next month'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () {
        presenters.forecast.reload();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => CashForecastScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  Widget _account(BuildContext context, MoneyAccount account) => ListTile(
    leading: Icon(moneyAccountIcon(account.kind)),
    title: Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          money(account.balance, _currency),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: account.balance < 0
                ? context.colors.negative
                : context.colors.ink,
          ),
        ),
      ),
    ),
    onTap: () => showMoneyAccountEditor(context, presenters, account, () {
      // Of all time, because they all count towards the balance.
      presenters.transactions.setFilter(
        TransactionFilter(moneyAccountId: account.id),
      );
      Navigator.pop(context);
      onShowTransactions();
    }),
  );

  List<Widget> _transfers(
    BuildContext context,
    MoneyAccountState state,
    List<MoneyAccount> accounts,
  ) {
    final transfers = state.transfers ?? const [];
    if (transfers.isEmpty) return const [];
    final names = {for (final account in accounts) account.id: account.name};
    return [
      const SizedBox(height: 24),
      Text('Transfers', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      RuledCard(
        children: [
          for (final transfer in transfers)
            ListTile(
              title: Text(
                '${names[transfer.fromId] ?? 'Deleted account'} to '
                '${names[transfer.toId] ?? 'Deleted account'}',
              ),
              subtitle: Text(
                '${money(transfer.amount, _currency)} · '
                '${dayLabel(transfer.date)}',
              ),
              trailing: IconButton(
                tooltip: 'Delete transfer',
                onPressed: state.saving
                    ? null
                    : () => _delete(
                        context,
                        'Delete this transfer?',
                        () => _presenter.deleteTransfer(transfer.id),
                      ),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ),
        ],
      ),
      if (transfers.length == MoneyAccountRepository.maxTransfers)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Showing the latest ${MoneyAccountRepository.maxTransfers}.',
          ),
        ),
    ];
  }

  List<Widget> _corrections(
    BuildContext context,
    MoneyAccountState state,
    List<MoneyAccount> accounts,
  ) {
    final corrections = state.corrections ?? const [];
    if (corrections.isEmpty) return const [];
    final names = {for (final account in accounts) account.id: account.name};
    return [
      const SizedBox(height: 24),
      Text('Corrections', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      RuledCard(
        children: [
          for (final correction in corrections)
            ListTile(
              title: Text(names[correction.accountId] ?? 'Account'),
              subtitle: Text(
                '${correction.amount > 0 ? '+' : '-'}'
                '${money(correction.amount.abs(), _currency)} · '
                '${dayLabel(correction.date)}',
              ),
              trailing: IconButton(
                tooltip: 'Delete correction',
                onPressed: state.saving
                    ? null
                    : () => _delete(
                        context,
                        'Delete this correction?',
                        () => _presenter.deleteCorrection(correction.id),
                      ),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ),
        ],
      ),
      if (corrections.length == MoneyAccountRepository.maxCorrections)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Showing the latest ${MoneyAccountRepository.maxCorrections}.',
          ),
        ),
    ];
  }
}
