import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/money_accounts/model/account_record.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/money_accounts/presenter/account_history_presenter.dart';
import '../features/money_accounts/presenter/money_account_presenter.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import '../widgets/category_badge.dart';
import '../widgets/empty_state.dart';
import '../widgets/updated_line.dart';
import 'account_record_sheet.dart';
import 'money_account_editor.dart';
import 'money_correction_editor.dart';
import 'money_transfer_editor.dart';
import 'transaction_editor.dart';

Future<void> openMoneyAccount(
  BuildContext context,
  AppPresenters presenters,
  String accountId,
) async {
  presenters.accountHistory.open(accountId);
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          MoneyAccountScreen(presenters: presenters, accountId: accountId),
    ),
  );
  presenters.accountHistory.close();
}

/// One money account with everything that changed its balance, like a bank
/// statement.
class MoneyAccountScreen extends StatelessWidget {
  final AppPresenters presenters;
  final String accountId;
  const MoneyAccountScreen({
    super.key,
    required this.presenters,
    required this.accountId,
  });

  AccountHistoryPresenter get _history => presenters.accountHistory;
  String _money(int amount) =>
      money(amount, presenters.auth.state.account?.currency ?? '');
  String _signed(int amount) =>
      '${amount < 0 ? '-' : '+'}${_money(amount.abs())}';

  Future<void> _edit(BuildContext context, MoneyAccount account) async {
    final deleted = await showMoneyAccountEditor(context, presenters, account);
    if (deleted && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.moneyAccounts,
    builder: (context, state) {
      final accounts = state.accounts ?? const <MoneyAccount>[];
      final account = accounts.where((a) => a.id == accountId).firstOrNull;
      return Scaffold(
        appBar: AppBar(
          title: Text(account?.name ?? 'Money account'),
          actions: [
            if (account != null && !state.fromCopy)
              IconButton(
                tooltip: 'Edit account',
                onPressed: () => _edit(context, account),
                icon: const Icon(AppIcons.pencilSimple),
              ),
          ],
        ),
        body: SafeArea(
          child: account == null
              ? const Center(
                  child: EmptyState(
                    icon: AppIcons.walletFill,
                    title: 'Not found',
                    message: 'This account no longer exists.',
                  ),
                )
              : PresenterBuilder(
                  presenter: presenters.categories,
                  builder: (context, categories) => PresenterBuilder(
                    presenter: _history,
                    builder: (context, history) =>
                        _content(context, account, state, history, {
                          for (final category in categories.categories)
                            category.id: category,
                        }),
                  ),
                ),
        ),
      );
    },
  );

  Widget _content(
    BuildContext context,
    MoneyAccount account,
    MoneyAccountState state,
    AccountHistoryState history,
    Map<String, Category> categories,
  ) {
    final records = history.records ?? const <AccountRecord>[];
    final names = {for (final other in state.choices) other.id: other.name};
    return RefreshIndicator(
      onRefresh: () async {
        presenters.moneyAccounts.reload();
        await _history.reload();
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding(context),
        itemCount: records.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) return _header(context, account, state);
          if (index == records.length + 1) {
            return _footer(context, account, history);
          }
          final record = records[index - 1];
          final newMonth =
              index == 1 ||
              periodOf(records[index - 2].date) != periodOf(record.date);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (newMonth) _month(context, record) else const Divider(),
              _record(context, account, record, names, categories),
            ],
          );
        },
      ),
    );
  }

  Widget _header(
    BuildContext context,
    MoneyAccount account,
    MoneyAccountState state,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (state.updatedAt case final at? when state.stale)
        UpdatedLine(at: at, today: presenters.moneyAccounts.today),
      Text('Balance', style: TextStyle(color: context.colors.mutedInk)),
      Text(
        _money(account.balance),
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: account.balance < 0 ? context.colors.negative : null,
        ),
      ),
      if (!state.fromCopy) ...[
        const SizedBox(height: 16),
        if (state.choices.length > 1) ...[
          OutlinedButton.icon(
            onPressed: () =>
                showMoneyTransferEditor(context, presenters, from: account),
            icon: const Icon(AppIcons.arrowsLeftRight),
            label: const Text('Move money'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: () =>
              showMoneyCorrectionEditor(context, presenters, account),
          icon: const Icon(AppIcons.slidersHorizontal),
          label: const Text('Correct the balance'),
        ),
      ],
    ],
  );

  Widget _month(BuildContext context, AccountRecord record) => Padding(
    padding: const EdgeInsets.only(top: 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          monthLabel(record.date),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final (left, right) in [
          (
            ('Started with', _money(record.monthStart)),
            ('Ended with', _money(record.monthEnd)),
          ),
          (
            ('Money in', _money(record.monthIn)),
            ('Money out', _money(record.monthOut)),
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, amount) in [left, right])
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(color: context.colors.mutedInk),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              amount,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Divider(color: context.colors.controlOutline),
      ],
    ),
  );

  Widget _record(
    BuildContext context,
    MoneyAccount account,
    AccountRecord record,
    Map<String, String> names,
    Map<String, Category> categories,
  ) {
    final category = categories[record.categoryId];
    final other = names[record.otherAccountId] ?? 'a deleted account';
    final (leading, title) = switch (record.kind) {
      RecordKind.transaction => (
        CategoryBadge(category),
        category?.name ?? 'Category',
      ),
      RecordKind.transfer => (
        const _RecordIcon(AppIcons.arrowsLeftRight),
        record.amount > 0 ? 'From $other' : 'To $other',
      ),
      RecordKind.correction => (
        const _RecordIcon(AppIcons.slidersHorizontal),
        'Balance corrected',
      ),
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: leading,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          dayLabel(record.date),
          if (record.note.isNotEmpty) record.note,
        ].join('\n'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _signed(record.amount),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: record.amount > 0
                      ? context.colors.positive
                      : context.colors.ink,
                ),
              ),
              Text(
                'Balance ${_money(record.balance)}',
                style: TextStyle(fontSize: 13, color: context.colors.mutedInk),
              ),
            ],
          ),
        ),
      ),
      onTap: () => record.kind == RecordKind.transaction
          ? showTransactionEditor(
              context,
              presenters,
              Transaction(
                id: record.id,
                type: record.amount > 0 ? EntryType.income : EntryType.expense,
                categoryId: record.categoryId!,
                amount: record.amount.abs(),
                date: record.date,
                note: record.note,
                moneyAccountId: account.id,
              ),
            )
          : showAccountRecord(context, presenters, account, record),
    );
  }

  Widget _footer(
    BuildContext context,
    MoneyAccount account,
    AccountHistoryState history,
  ) {
    if (history.loadError case final error?) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Text(error, textAlign: TextAlign.center),
            TextButton(
              onPressed: _history.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (history.records == null || history.hasMore) {
      // Only built when the end of the list comes near.
      if (history.hasMore) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _history.loadMore(),
        );
      }
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      children: [
        if (history.records!.isEmpty) const SizedBox(height: 24),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Balance when you added it'),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _money(account.opening),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// As large as a [CategoryBadge], for records without a category.
class _RecordIcon extends StatelessWidget {
  final IconData icon;
  const _RecordIcon(this.icon);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 36,
    child: Icon(icon, size: 20, color: context.colors.mutedInk),
  );
}
