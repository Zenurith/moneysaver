import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/debts/model/debt.dart';
import '../models/finance.dart';

/// Asks what is still owed for [debt], for example from a statement.
Future<void> showDebtBalanceEditor(
  BuildContext context,
  AppPresenters presenters,
  Debt debt,
) async {
  presenters.debts.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DebtBalanceEditor(presenters: presenters, debt: debt),
  );
}

class DebtBalanceEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Debt debt;
  const DebtBalanceEditor({
    super.key,
    required this.presenters,
    required this.debt,
  });

  @override
  State<DebtBalanceEditor> createState() => _DebtBalanceEditorState();
}

class _DebtBalanceEditorState extends State<DebtBalanceEditor> {
  final _form = GlobalKey<FormState>();
  final _owed = TextEditingController();

  @override
  void dispose() {
    _owed.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.debts.updateBalance(
      widget.debt,
      DebtInputRules.units(_owed.text)!,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.debts,
    builder: (context, state) {
      final currency = widget.presenters.auth.state.account?.currency ?? '';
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
                'Update ${widget.debt.name}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${money(widget.debt.owed, currency)} left in the app. Enter '
                'what is really left, with every payment so far taken off.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('debt balance'),
                controller: _owed,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Left to pay now',
                  suffixText: currency,
                ),
                validator: DebtInputRules.owed,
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
                child: Text(state.saving ? 'One moment…' : 'Save balance'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
