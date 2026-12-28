import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/transactions/model/deleted_transaction.dart';
import '../features/transactions/presenter/deleted_transaction_presenter.dart';
import '../models/finance.dart';
import '../widgets/category_badge.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/empty_state.dart';

/// Says that a transaction was deleted, with a few seconds to bring it back.
void showTransactionDeleted(
  ScaffoldMessengerState messenger,
  DeletedTransactionPresenter presenter,
  String id,
) => messenger
  ..clearSnackBars()
  ..showSnackBar(
    SnackBar(
      content: const Text('Transaction deleted'),
      duration: const Duration(seconds: 6),
      // With an action it would stay until it is dismissed.
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          final restored = await presenter.restore(id);
          final error = presenter.state.error;
          if (!restored && error != null && messenger.mounted) {
            messenger.showSnackBar(SnackBar(content: Text(error)));
          }
        },
      ),
    ),
  );

/// The transactions deleted in the last 30 days, opened from Settings.
class DeletedTransactionsScreen extends StatelessWidget {
  final DeletedTransactionPresenter presenter;
  final String currency;
  const DeletedTransactionsScreen({
    super.key,
    required this.presenter,
    required this.currency,
  });

  Future<void> _erase(BuildContext context, DeletedTransaction item) async {
    if (await confirmDelete(context, 'Delete this transaction for good?')) {
      await presenter.erase(item.id);
    }
  }

  Future<void> _eraseAll(BuildContext context) async {
    final confirmed = await confirmDelete(
      context,
      'Delete everything for good?',
      message: 'None of these transactions can be restored after this.',
      action: 'Delete all',
    );
    if (confirmed) await presenter.eraseAll();
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenter,
    builder: (context, state) {
      final items = state.items ?? const <DeletedTransaction>[];
      return Scaffold(
        appBar: AppBar(
          title: const Text('Recently deleted'),
          actions: [
            if (items.isNotEmpty)
              IconButton(
                tooltip: 'Delete all for good',
                onPressed: state.saving ? null : () => _eraseAll(context),
                icon: const Icon(AppIcons.trash),
              ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: presenter.reload,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pagePadding(context),
              itemCount: items.length + 2,
              itemBuilder: (context, index) => index == 0
                  ? _top(context, state)
                  : index <= items.length
                  ? _row(context, state, items[index - 1])
                  : items.length == DeletedTransactionRepository.maxItems
                  ? const Text(
                      'Showing the latest '
                      '${DeletedTransactionRepository.maxItems}.',
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
    },
  );

  Widget _top(BuildContext context, DeletedTransactionState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (state.error case final error?)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      if (state.loadError case final error?)
        Row(
          children: [
            Expanded(child: Text(error)),
            TextButton(
              onPressed: presenter.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      if (state.items case final items?)
        items.isEmpty
            ? const EmptyState(
                icon: AppIcons.trash,
                title: 'Nothing here',
                message:
                    'A transaction you delete stays here for '
                    '${DeletedTransactionRepository.days} days, in case you '
                    'want it back.',
              )
            : const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'These do not count anywhere. They are deleted for good '
                  'after ${DeletedTransactionRepository.days} days.',
                ),
              )
      else if (state.loading)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
    ],
  );

  Widget _row(
    BuildContext context,
    DeletedTransactionState state,
    DeletedTransaction item,
  ) {
    final income = item.category.type == EntryType.income;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CategoryBadge(item.category),
          title: Text(
            '${income ? '+' : '-'}${money(item.amount, currency)}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: income ? context.colors.positive : context.colors.ink,
            ),
          ),
          subtitle: Text(
            [
              item.category.name,
              if (item.note.isNotEmpty) item.note,
              dayLabel(item.date),
              item.daysLeft == 1 ? '1 day left' : '${item.daysLeft} days left',
            ].join('\n'),
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          children: [
            TextButton(
              onPressed: state.saving ? null : () => _erase(context, item),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Delete for good'),
            ),
            TextButton(
              onPressed: state.saving ? null : () => presenter.restore(item.id),
              child: const Text('Restore'),
            ),
          ],
        ),
      ],
    );
  }
}
