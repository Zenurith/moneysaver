import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/motion.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/overview/presenter/overview_presenter.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import '../widgets/bills_card.dart';
import '../widgets/debts_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/money_accounts_card.dart';
import '../widgets/month_cover.dart';
import '../widgets/month_picker.dart';
import '../widgets/ruled_card.dart';
import '../widgets/savings_card.dart';
import '../widgets/section_card.dart';
import '../widgets/spending_bars.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/updated_line.dart';
import '../widgets/waiting_notice.dart';
import '../widgets/wishlist_card.dart';
import 'affordability_screen.dart';
import 'bills_screen.dart';
import 'debts_screen.dart';
import 'money_accounts_screen.dart';
import 'savings_screen.dart';
import 'transaction_editor.dart';
import 'wishlist_screen.dart';

class OverviewTab extends StatelessWidget {
  final AppPresenters presenters;

  /// Opens the Transactions tab.
  final VoidCallback onShowTransactions;
  const OverviewTab({
    super.key,
    required this.presenters,
    required this.onShowTransactions,
  });

  String get _currency => presenters.auth.state.account?.currency ?? '';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      onPressed: () => showTransactionEditor(context, presenters),
      icon: const Icon(AppIcons.plus),
      label: const Text('Add transaction'),
    ),
    body: PresenterBuilder(
      presenter: presenters.categories,
      builder: (context, categories) => PresenterBuilder(
        presenter: presenters.overview,
        builder: (context, state) => RefreshIndicator(
          onRefresh: () => Future.wait([
            presenters.overview.reload(),
            presenters.moneyAccounts.reload(),
            presenters.savings.reload(),
            presenters.bills.reload(),
            presenters.debts.reload(),
            presenters.wishlist.reload(),
          ]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Leaves room for the add button below the last row.
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
            children: [
              MonthPicker(
                month: state.month,
                onChanged: presenters.overview.showMonth,
              ),
              SizedBox(
                height: 8,
                child: state.outdated
                    ? const Center(child: LinearProgressIndicator(minHeight: 2))
                    : null,
              ),
              WaitingNotice(presenters: presenters),
              ..._content(context, state, {
                for (final category in categories.categories)
                  category.id: category,
              }),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(
    BuildContext context,
    OverviewState state,
    Map<String, Category> categories,
  ) {
    final summary = state.summary;
    return [
      if (state.error case final error?)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(child: Text(error)),
              TextButton(
                onPressed: presenters.overview.reload,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      if (state.updatedAt case final at? when state.stale && !state.outdated)
        UpdatedLine(at: at, today: presenters.overview.today),
      if (summary == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        // What they open may have been saved, even if this month was not.
        else if (state.error != null)
          _shortcuts(context),
      ] else if (summary.isEmpty) ...[
        _figures(
          context,
          state,
          EmptyState(
            icon: AppIcons.squaresFourFill,
            title: 'Nothing to show yet',
            message:
                'Nothing recorded for '
                '${monthLabel(state.summaryMonth ?? state.month)}.',
          ),
        ),
        _shortcuts(context),
      ] else ...[
        _figures(
          context,
          state,
          MonthCover(summary: summary, currency: _currency),
        ),
        const SizedBox(height: 16),
        _shortcuts(context),
        _figures(
          context,
          state,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary.spendingByCategory.isNotEmpty) ...[
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Spending by category',
                  child: SpendingBars(
                    totals: summary.spendingByCategory,
                    categories: categories,
                    currency: _currency,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent transactions',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      presenters.transactions.setFilter(
                        TransactionFilter(month: state.month),
                      );
                      onShowTransactions();
                    },
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RuledCard(
                children: [
                  for (final transaction in summary.recent)
                    TransactionTile(
                      transaction: transaction,
                      category: categories[transaction.categoryId],
                      currency: _currency,
                      showDate: true,
                      onTap: state.fromCopy
                          ? null
                          : () => showTransactionEditor(
                              context,
                              presenters,
                              transaction,
                            ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ];
  }

  /// Dims figures of another month and stops them being tapped or read out
  /// until the chosen month has loaded.
  Widget _figures(BuildContext context, OverviewState state, Widget child) =>
      ExcludeSemantics(
        excluding: state.outdated,
        child: IgnorePointer(
          ignoring: state.outdated,
          child: AnimatedOpacity(
            opacity: state.outdated ? .4 : 1,
            duration: motion(context, 150),
            child: child,
          ),
        ),
      );

  Widget _shortcuts(BuildContext context) => Column(
    children: [
      _moneyAccounts(context),
      const SizedBox(height: 12),
      _billsAndSavings(context),
      const SizedBox(height: 12),
      _debts(context),
      const SizedBox(height: 12),
      _wishlist(context),
      const SizedBox(height: 12),
      _affordability(context),
    ],
  );

  Widget _moneyAccounts(BuildContext context) => PresenterBuilder(
    presenter: presenters.moneyAccounts,
    builder: (context, state) => MoneyAccountsCard(
      state: state,
      currency: _currency,
      today: presenters.moneyAccounts.today,
      onTap: () {
        if (state.loadError != null) presenters.moneyAccounts.reload();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => MoneyAccountsScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  Widget _affordability(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(AppIcons.calculatorFill),
      title: const Text('Can I afford it?'),
      subtitle: const Text('Check a new loan or instalment'),
      trailing: const Icon(AppIcons.caretRight),
      onTap: () {
        presenters.affordability.open();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => AffordabilityScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  /// Side by side where there is room.
  Widget _billsAndSavings(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < 600
        ? Column(
            children: [
              _bills(context),
              const SizedBox(height: 12),
              _savings(context),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _bills(context)),
              const SizedBox(width: 16),
              Expanded(child: _savings(context)),
            ],
          ),
  );

  Widget _bills(BuildContext context) => PresenterBuilder(
    presenter: presenters.bills,
    builder: (context, state) => BillsCard(
      state: state,
      currency: _currency,
      today: presenters.bills.today,
      onTap: () {
        if (state.loadError != null) presenters.bills.reload();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => BillsScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  Widget _debts(BuildContext context) => PresenterBuilder(
    presenter: presenters.debts,
    builder: (context, state) => DebtsCard(
      state: state,
      currency: _currency,
      today: presenters.debts.today,
      monthAfter: presenters.debts.monthAfter,
      onTap: () {
        presenters.debts.openPlanner();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => DebtsScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  Widget _wishlist(BuildContext context) => PresenterBuilder(
    presenter: presenters.wishlist,
    builder: (context, state) => WishlistCard(
      state: state,
      currency: _currency,
      today: presenters.wishlist.today,
      onTap: () {
        if (state.loadError != null) presenters.wishlist.reload();
        presenters.monthMoney.reload();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => WishlistScreen(presenters: presenters),
          ),
        );
      },
    ),
  );

  Widget _savings(BuildContext context) => PresenterBuilder(
    presenter: presenters.savings,
    builder: (context, state) => SavingsCard(
      state: state,
      currency: _currency,
      today: presenters.savings.today,
      onTap: () {
        if (state.loadError != null) presenters.savings.reload();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => SavingsScreen(presenters: presenters),
          ),
        );
      },
    ),
  );
}
