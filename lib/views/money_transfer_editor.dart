import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../models/finance.dart';
import '../widgets/date_choice.dart';
import '../widgets/money_account_choice.dart';

/// Asks how much to move, and between which money accounts. [from] is
/// preselected.
Future<void> showMoneyTransferEditor(
  BuildContext context,
  AppPresenters presenters, {
  MoneyAccount? from,
}) async {
  presenters.moneyAccounts.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => MoneyTransferEditor(presenters: presenters, from: from),
  );
}

class MoneyTransferEditor extends StatefulWidget {
  final AppPresenters presenters;
  final MoneyAccount? from;
  const MoneyTransferEditor({super.key, required this.presenters, this.from});

  @override
  State<MoneyTransferEditor> createState() => _MoneyTransferEditorState();
}

class _MoneyTransferEditorState extends State<MoneyTransferEditor> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  late var _date = widget.presenters.moneyAccounts.today;
  late var _fromId = widget.from?.id;
  String? _toId;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: widget.presenters.moneyAccounts.today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.moneyAccounts.transfer(
      fromId: _fromId,
      toId: _toId,
      amount: minorUnits(_amount.text)!,
      date: _date,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.moneyAccounts,
    builder: (context, state) {
      final accounts = state.accounts ?? const <MoneyAccount>[];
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
              Text('Move money', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              const Text(
                'Like taking cash out of your bank. This does not count as '
                'spending.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('transfer amount'),
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: MoneyAccountInputRules.amount,
              ),
              const SizedBox(height: 16),
              MoneyAccountChoice(
                key: const ValueKey('from'),
                label: 'From',
                accounts: accounts,
                selected: _fromId,
                onChanged: (id) => setState(() {
                  _fromId = id;
                  if (_toId == id) _toId = null;
                }),
              ),
              const SizedBox(height: 16),
              MoneyAccountChoice(
                key: const ValueKey('to'),
                label: 'To',
                accounts: [
                  for (final account in accounts)
                    if (account.id != _fromId) account,
                ],
                selected: _toId,
                onChanged: (id) => setState(() => _toId = id),
              ),
              const SizedBox(height: 16),
              DateChoice(
                date: _date,
                today: widget.presenters.moneyAccounts.today,
                onChanged: (date) => setState(() => _date = date),
                onPickOther: _pickDate,
              ),
              if (state.error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: state.saving ? null : _save,
                child: Text(state.saving ? 'One moment…' : 'Move money'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
