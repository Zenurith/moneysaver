import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../models/finance.dart';
import '../widgets/date_choice.dart';

/// Asks for an amount to add to the open goal, or to take out of it.
Future<void> showSavingsEntryEditor(
  BuildContext context,
  AppPresenters presenters,
  SavingsType type,
) async {
  final messenger = ScaffoldMessenger.of(context);
  presenters.savings.beginEditing();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SavingsEntryEditor(presenters: presenters, type: type),
  );
  if (saved == true && context.mounted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          type == SavingsType.deposit ? 'Money added' : 'Money taken out',
        ),
      ),
    );
  }
}

class SavingsEntryEditor extends StatefulWidget {
  final AppPresenters presenters;
  final SavingsType type;
  const SavingsEntryEditor({
    super.key,
    required this.presenters,
    required this.type,
  });

  @override
  State<SavingsEntryEditor> createState() => _SavingsEntryEditorState();
}

class _SavingsEntryEditorState extends State<SavingsEntryEditor> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  late var _date = widget.presenters.savings.today;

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
      lastDate: widget.presenters.savings.today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.savings.addEntry(
      widget.type,
      minorUnits(_amount.text)!,
      _date,
    );
    if (saved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.savings,
    builder: (context, state) {
      final currency = widget.presenters.auth.state.account?.currency ?? '';
      final withdrawal = widget.type == SavingsType.withdrawal;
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
                withdrawal ? 'Take money out' : 'Add money',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('entry amount'),
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  suffixText: currency,
                  helperText: withdrawal
                      ? '${money(state.openGoal?.saved ?? 0, currency)} saved'
                      : null,
                ),
                validator: SavingsInputRules.amount,
              ),
              const SizedBox(height: 16),
              DateChoice(
                date: _date,
                today: widget.presenters.savings.today,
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
                child: Text(state.saving ? 'One moment…' : 'Save'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
