import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/money_accounts/presenter/money_account_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import '../widgets/money_account_choice.dart';
import '../widgets/ruled_card.dart';
import '../widgets/updated_line.dart';
import '../widgets/waiting_notice.dart';
import 'cash_forecast_screen.dart';
import 'money_account_editor.dart';
import 'money_account_screen.dart';
import 'money_transfer_editor.dart';

/// Every money account with its balance, opened from the Overview.
class MoneyAccountsScreen extends StatelessWidget {
  final AppPresenters presenters;

  const MoneyAccountsScreen({super.key, required this.presenters});

  MoneyAccountPresenter get _presenter => presenters.moneyAccounts;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Money accounts')),
      floatingActionButton: state.accounts == null || state.fromCopy
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showMoneyAccountEditor(context, presenters),
              icon: const Icon(AppIcons.plus),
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
    WaitingNotice(presenters: presenters),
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
    if (state.updatedAt case final at? when state.stale)
      UpdatedLine(at: at, today: _presenter.today),
    if (state.accounts case final accounts?)
      if (accounts.isEmpty)
        const EmptyState(
          icon: AppIcons.walletFill,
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
        if (accounts.length > 1 && !state.fromCopy) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => showMoneyTransferEditor(context, presenters),
            icon: const Icon(AppIcons.arrowsLeftRight),
            label: const Text('Move money'),
          ),
        ],
        const SizedBox(height: 16),
        _forecast(context),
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
      leading: const Icon(AppIcons.chartLineUpFill),
      title: const Text('Cash forecast'),
      subtitle: const Text('What you may have left next month'),
      trailing: const Icon(AppIcons.caretRight),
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
    onTap: () => openMoneyAccount(context, presenters, account.id),
  );
}
