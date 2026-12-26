import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/category_choice.dart';
import '../widgets/date_choice.dart';
import 'money_account_field.dart';

/// Opens the editor.
Future<void> showTransactionEditor(
  BuildContext context,
  AppPresenters presenters, [
  Transaction? transaction,
]) async {
  presenters.transactions.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        TransactionEditor(presenters: presenters, transaction: transaction),
  );
}

/// Bottom sheet for adding a transaction, or editing and deleting
/// [transaction]. Closes with a message once the change is saved.
class TransactionEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Transaction? transaction;
  const TransactionEditor({
    super.key,
    required this.presenters,
    this.transaction,
  });

  @override
  State<TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends State<TransactionEditor> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: switch (widget.transaction) {
      final transaction? => amountInput(transaction.amount),
      null => '',
    },
  );
  late final _note = TextEditingController(text: widget.transaction?.note);
  late var _type = widget.transaction?.type ?? EntryType.expense;
  late var _categoryId = widget.transaction?.categoryId;
  late var _date =
      widget.transaction?.date ?? widget.presenters.transactions.today;

  /// An older transaction without an account stays that way.
  late var _moneyAccountId = switch (widget.transaction) {
    final transaction? => transaction.moneyAccountId,
    null => suggestedAccount(widget.presenters),
  };

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = widget.presenters.transactions.today;
    final first = DateTime(2000), last = DateTime(today.year + 1, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(first) ? _date : first,
      lastDate: _date.isAfter(last) ? _date : last,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.transactions.save(
      TransactionDraft(
        type: _type,
        categoryId: _categoryId!,
        amount: minorUnits(_amount.text)!,
        date: _date,
        note: _note.text,
        moneyAccountId: _moneyAccountId,
      ),
      id: widget.transaction?.id,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  Future<void> _delete(Transaction transaction) async {
    if (!await confirmDelete(context, 'Delete this transaction?')) return;
    if (!mounted) return;
    final deleted = await widget.presenters.transactions.delete(transaction.id);
    if (deleted && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.transactions,
    builder: (context, state) {
      final transaction = widget.transaction;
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
                transaction == null ? 'New transaction' : 'Edit transaction',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              SegmentedButton<EntryType>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: EntryType.expense,
                    label: Text('Expense'),
                  ),
                  ButtonSegment(value: EntryType.income, label: Text('Income')),
                ],
                selected: {_type},
                onSelectionChanged: (value) => setState(() {
                  _type = value.single;
                  _categoryId = null;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('amount'),
                controller: _amount,
                autofocus: transaction == null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: TransactionInputRules.amount,
              ),
              const SizedBox(height: 16),
              _categoryField(),
              MoneyAccountField(
                presenters: widget.presenters,
                selected: _moneyAccountId,
                onChanged: (id) => setState(() => _moneyAccountId = id),
              ),
              const SizedBox(height: 16),
              DateChoice(
                date: _date,
                today: widget.presenters.transactions.today,
                onChanged: (date) => setState(() => _date = date),
                onPickOther: _pickDate,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('note'),
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                validator: TransactionInputRules.note,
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
              if (transaction != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(transaction),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete transaction'),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _categoryField() => PresenterBuilder(
    presenter: widget.presenters.categories,
    builder: (context, state) {
      final categories = state.ofType(_type);
      if (categories.isEmpty) {
        if (state.loading) return const LinearProgressIndicator();
        return Row(
          children: [
            Expanded(
              child: Text(
                state.loadError ?? 'Add a category in Settings first.',
              ),
            ),
            if (state.loadError != null)
              TextButton(
                onPressed: widget.presenters.categories.reload,
                child: const Text('Try again'),
              ),
          ],
        );
      }
      final ids = [for (final category in categories) category.id];
      return CategoryChoice(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('category ${ids.join()}'),
        categories: categories,
        frequent: widget.presenters.recentChoices.state.categoryIds,
        initialValue: ids.contains(_categoryId) ? _categoryId : null,
        onChanged: (value) => _categoryId = value,
        validator: TransactionInputRules.categoryId,
      );
    },
  );
}
