import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/transactions/model/waiting_transaction.dart';
import '../features/transactions/presenter/waiting_transaction_presenter.dart';
import '../widgets/status_line.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/waiting_notice.dart';
import 'transaction_editor.dart';

/// What is only on this phone, above the other transactions. Takes no room when
/// everything was sent.
class WaitingTransactions extends StatelessWidget {
  final AppPresenters presenters;
  final Map<String, Category> categories;
  const WaitingTransactions({
    super.key,
    required this.presenters,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.waiting,
    builder: (context, state) => state.items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _heading(context, state),
                WaitingNotice(presenters: presenters),
                if (state.offline && !state.sending)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Cannot reach Money Saver. This tries again by itself '
                      'while the app is open.',
                      style: TextStyle(color: context.colors.mutedInk),
                    ),
                  ),
                // The newest first, like the list below.
                for (final item in state.items.reversed) ...[
                  const Divider(),
                  _row(context, item),
                ],
              ],
            ),
          ),
  );

  Widget _heading(BuildContext context, WaitingTransactionState state) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      Text('Waiting to send', style: Theme.of(context).textTheme.titleLarge),
      TextButton(
        onPressed: state.sending
            ? null
            : () => unawaited(presenters.waiting.send()),
        child: Text(state.sending ? 'Sending…' : 'Send now'),
      ),
    ],
  );

  Widget _row(BuildContext context, WaitingTransaction item) {
    final transaction = item.draft.withId(item.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTileTheme.merge(
          contentPadding: EdgeInsets.zero,
          child: TransactionTile(
            transaction: transaction,
            category: categories[transaction.categoryId],
            currency: presenters.auth.state.account?.currency ?? '',
            showDate: true,
            onTap: () =>
                showTransactionEditor(context, presenters, transaction),
          ),
        ),
        if (item.problem case final problem?)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: StatusLine(
              icon: AppIcons.warningCircle,
              color: context.colors.negative,
              text: 'Needs attention: $problem',
            ),
          ),
      ],
    );
  }
}
