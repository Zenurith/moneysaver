import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/transactions/model/transaction.dart';
import '../features/transactions/presenter/transaction_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/updated_line.dart';
import 'transaction_editor.dart';
import 'transaction_filters.dart';
import 'waiting_transactions.dart';

class TransactionsTab extends StatelessWidget {
  final AppPresenters presenters;
  const TransactionsTab({super.key, required this.presenters});

  TransactionPresenter get _presenter => presenters.transactions;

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
        presenter: presenters.moneyAccounts,
        builder: (context, _) => PresenterBuilder(
          presenter: _presenter,
          builder: (context, state) => _list(context, state, {
            for (final category in categories.categories) category.id: category,
          }),
        ),
      ),
    ),
  );

  Widget _list(
    BuildContext context,
    TransactionState state,
    Map<String, Category> categories,
  ) {
    final items = state.items;
    return RefreshIndicator(
      onRefresh: _presenter.reload,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        // Leaves room for the add button below the last row.
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
        itemCount: items.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TransactionFilters(
                  presenter: _presenter,
                  categories: categories.values.toList(),
                  accounts: presenters.moneyAccounts.state.accounts ?? const [],
                ),
                WaitingTransactions(
                  presenters: presenters,
                  categories: categories,
                ),
                if (state.updatedAt case final at? when state.stale)
                  UpdatedLine(at: at, today: _presenter.today),
              ],
            );
          }
          if (index == items.length + 1) return _footer(state);
          final item = items[index - 1];
          final newDay = index == 1 || items[index - 2].date != item.date;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (newDay) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Text(
                    dayLabel(item.date),
                    style: TextStyle(
                      color: context.colors.mutedInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                // A darker rule starts each day.
                Divider(color: context.colors.controlOutline),
              ] else
                const Divider(),
              _row(
                context,
                item,
                categories[item.categoryId],
                canChange: !state.fromCopy,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(
    BuildContext context,
    Transaction item,
    Category? category, {
    required bool canChange,
  }) => ListTileTheme.merge(
    contentPadding: EdgeInsets.zero,
    child: TransactionTile(
      transaction: item,
      category: category,
      currency: presenters.auth.state.account?.currency ?? '',
      onTap: canChange
          ? () => showTransactionEditor(context, presenters, item)
          : null,
    ),
  );

  Widget _footer(TransactionState state) {
    if (state.loadError case final error?) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            if (state.fromCopy && state.hasMore) ...[
              const Text(
                'Only the newest ${TransactionPresenter.pageSize} are saved on this phone.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
            ],
            Text(error, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => unawaited(_presenter.reload()),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (state.loadingMore || (state.loading && state.items.isEmpty)) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.items.isEmpty) {
      final month = state.filter.month;
      return state.filter.narrowed
          ? const EmptyState(
              icon: AppIcons.magnifyingGlass,
              title: 'No matches',
              message: 'Try changing the search or filters.',
            )
          : EmptyState(
              icon: AppIcons.arrowsLeftRight,
              title: 'No transactions yet',
              message: month == null
                  ? 'Add your first income or expense.'
                  : 'Nothing recorded for ${monthLabel(month)}.',
            );
    }
    if (!state.hasMore) return const SizedBox.shrink();
    return Center(
      child: TextButton(
        onPressed: state.loading ? null : _presenter.loadMore,
        child: const Text('Show more'),
      ),
    );
  }
}
