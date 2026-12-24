import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/overview/model/month_summary.dart';
import '../features/overview/presenter/overview_presenter.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import '../widgets/bills_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/month_picker.dart';
import '../widgets/savings_card.dart';
import '../widgets/section_card.dart';
import '../widgets/spending_bars.dart';
import '../widgets/transaction_tile.dart';
import 'bills_screen.dart';
import 'savings_screen.dart';
import 'transaction_editor.dart';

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
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add transaction'),
    ),
    body: PresenterBuilder(
      presenter: presenters.categories,
      builder: (context, categories) => PresenterBuilder(
        presenter: presenters.overview,
        builder: (context, state) => RefreshIndicator(
          onRefresh: () => Future.wait([
            presenters.overview.reload(),
            presenters.savings.reload(),
            presenters.bills.reload(),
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
              const SizedBox(height: 8),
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
      if (summary == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (summary.isEmpty) ...[
        EmptyState(
          icon: Icons.grid_view_rounded,
          title: 'Nothing to show yet',
          message: 'Nothing recorded for ${monthLabel(state.month)}.',
        ),
        _bills(context),
        const SizedBox(height: 16),
        _savings(context),
      ] else ...[
        _totals(context, summary),
        const SizedBox(height: 16),
        _bills(context),
        const SizedBox(height: 16),
        _savings(context),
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
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final transaction in summary.recent)
                TransactionTile(
                  transaction: transaction,
                  category: categories[transaction.categoryId],
                  currency: _currency,
                  showDate: true,
                  onTap: () =>
                      showTransactionEditor(context, presenters, transaction),
                ),
            ],
          ),
        ),
      ],
    ];
  }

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

  Widget _savings(BuildContext context) => PresenterBuilder(
    presenter: presenters.savings,
    builder: (context, state) => SavingsCard(
      state: state,
      currency: _currency,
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

  Widget _totals(BuildContext context, MonthSummary summary) {
    Widget amount(String text, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, style: style),
    );
    Widget figure(String label, IconData icon, int value) => Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: mutedInk),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: mutedInk),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            amount(
              money(value, _currency),
              const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              summary.left < 0 ? 'Overspent by' : 'Left over',
              style: const TextStyle(color: mutedInk),
            ),
            const SizedBox(height: 4),
            amount(
              money(summary.left.abs(), _currency),
              Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                figure('Income', Icons.south_west_rounded, summary.income),
                const SizedBox(width: 16),
                figure('Spending', Icons.north_east_rounded, summary.spending),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
