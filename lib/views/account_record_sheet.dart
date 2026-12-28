import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/account_record.dart';
import '../features/money_accounts/model/money_account.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';

/// The details of a transfer or a correction of [account], which can only be
/// deleted.
Future<void> showAccountRecord(
  BuildContext context,
  AppPresenters presenters,
  MoneyAccount account,
  AccountRecord record,
) async {
  presenters.moneyAccounts.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => AccountRecordSheet(
      presenters: presenters,
      account: account,
      record: record,
    ),
  );
}

class AccountRecordSheet extends StatelessWidget {
  final AppPresenters presenters;
  final MoneyAccount account;
  final AccountRecord record;
  const AccountRecordSheet({
    super.key,
    required this.presenters,
    required this.account,
    required this.record,
  });

  bool get _isTransfer => record.kind == RecordKind.transfer;
  String get _name => _isTransfer ? 'transfer' : 'correction';

  Future<void> _delete(BuildContext context) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this $_name?',
      message: _isTransfer && record.otherAccountId != null
          ? 'The balances of both accounts will change back.'
          : 'The balance will change back.',
    );
    if (!confirmed) return;
    final accounts = presenters.moneyAccounts;
    final deleted = _isTransfer
        ? await accounts.deleteTransfer(record.id)
        : await accounts.deleteCorrection(record.id);
    if (deleted && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.moneyAccounts,
    builder: (context, state) {
      final error = Theme.of(context).colorScheme.error;
      final currency = presenters.auth.state.account?.currency ?? '';
      final amount = money(record.amount.abs(), currency);
      final other =
          state.accounts
              ?.where((other) => other.id == record.otherAccountId)
              .firstOrNull
              ?.name ??
          'a deleted account';
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isTransfer ? 'Money moved' : 'Balance corrected',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              _isTransfer
                  ? record.amount > 0
                        ? '$amount from $other to ${account.name}'
                        : '$amount from ${account.name} to $other'
                  : 'There was $amount ${record.amount > 0 ? 'more' : 'less'} '
                        'in ${account.name} than recorded.',
            ),
            const SizedBox(height: 4),
            Text(dayLabel(record.date)),
            if (state.error case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(message, style: TextStyle(color: error)),
                ),
              ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: state.saving ? null : () => _delete(context),
              style: TextButton.styleFrom(foregroundColor: error),
              child: Text(state.saving ? 'One moment…' : 'Delete $_name'),
            ),
          ],
        ),
      );
    },
  );
}
