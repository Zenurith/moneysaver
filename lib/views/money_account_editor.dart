import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/money_account_choice.dart';
import 'money_correction_editor.dart';

/// What the user chose to do instead of editing.
enum _Next { correct, transactions }

/// Opens the editor, and then what the user chose there. [onShowTransactions]
/// is called to show the transactions of [account].
Future<void> showMoneyAccountEditor(
  BuildContext context,
  AppPresenters presenters, [
  MoneyAccount? account,
  VoidCallback? onShowTransactions,
]) async {
  presenters.moneyAccounts.beginEditing();
  final next = await showModalBottomSheet<_Next>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        MoneyAccountEditor(presenters: presenters, account: account),
  );
  if (account == null || !context.mounted) return;
  switch (next) {
    case _Next.correct:
      await showMoneyCorrectionEditor(context, presenters, account);
    case _Next.transactions:
      onShowTransactions?.call();
    case null:
  }
}

/// Bottom sheet for adding a money account, or editing and deleting [account].
/// Closes with a [_Next] when the user wants to do something else instead.
class MoneyAccountEditor extends StatefulWidget {
  final AppPresenters presenters;
  final MoneyAccount? account;
  const MoneyAccountEditor({super.key, required this.presenters, this.account});

  @override
  State<MoneyAccountEditor> createState() => _MoneyAccountEditorState();
}

class _MoneyAccountEditorState extends State<MoneyAccountEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.account?.name);
  late final _opening = TextEditingController(
    text: switch (widget.account) {
      final account? => amountInput(account.opening),
      null => '',
    },
  );
  late var _kind = widget.account?.kind ?? MoneyAccountKind.bank;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.moneyAccounts.save(
      MoneyAccountDraft(
        name: _name.text,
        kind: _kind,
        opening: MoneyAccountInputRules.openingUnits(_opening.text)!,
      ),
      id: widget.account?.id,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  Future<void> _delete(MoneyAccount account) async {
    final confirmed = await confirmDelete(
      context,
      'Delete ${account.name}?',
      message:
          'Its transactions stay in your reports, without an account. '
          'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    final deleted = await widget.presenters.moneyAccounts.delete(account.id);
    if (deleted && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.moneyAccounts,
    builder: (context, state) {
      final account = widget.account;
      final error = Theme.of(context).colorScheme.error;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                account == null ? 'New money account' : 'Edit money account',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('account name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name, like Maybank',
                ),
                validator: MoneyAccountInputRules.name,
              ),
              const SizedBox(height: 16),
              const Text('Type'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (kind, label) in const [
                    (MoneyAccountKind.bank, 'Bank'),
                    (MoneyAccountKind.cash, 'Cash'),
                    (MoneyAccountKind.ewallet, 'E-wallet'),
                  ])
                    ChoicePill(
                      label: label,
                      icon: moneyAccountIcon(kind),
                      selected: _kind == kind,
                      onTap: () => setState(() => _kind = kind),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('opening balance'),
                controller: _opening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: account == null
                      ? 'Balance now'
                      : 'Balance when you added it',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                  helperText: account == null
                      ? 'For anything you paid before now, choose '
                            '“No account”. It is already in this balance.'
                      : 'Changing this changes the balance today by the same '
                            'amount.',
                  helperMaxLines: 3,
                ),
                validator: MoneyAccountInputRules.opening,
              ),
              if (state.error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(message, style: TextStyle(color: error)),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: state.saving ? null : _save,
                child: Text(state.saving ? 'One moment…' : 'Save'),
              ),
              if (account != null) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: state.saving
                      ? null
                      : () => Navigator.pop(context, _Next.transactions),
                  child: const Text('See transactions'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: state.saving
                      ? null
                      : () => Navigator.pop(context, _Next.correct),
                  child: const Text('Correct the balance'),
                ),
                TextButton(
                  onPressed: state.saving ? null : () => _delete(account),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete money account'),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
