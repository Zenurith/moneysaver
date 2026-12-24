import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';

/// Opens the editor and confirms the change once it is saved. Returns whether
/// the bill was deleted.
Future<bool> showBillEditor(
  BuildContext context,
  AppPresenters presenters, [
  Bill? bill,
]) async {
  final messenger = ScaffoldMessenger.of(context);
  presenters.bills.beginEditing();
  final deleted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => BillEditor(presenters: presenters, bill: bill),
  );
  if (deleted != null && context.mounted) {
    messenger.showSnackBar(
      SnackBar(content: Text(deleted ? 'Bill deleted' : 'Bill saved')),
    );
  }
  return deleted ?? false;
}

/// Bottom sheet for adding a bill, or editing and deleting [bill]. Closes with
/// true after deleting and false after saving.
class BillEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Bill? bill;
  const BillEditor({super.key, required this.presenters, this.bill});

  @override
  State<BillEditor> createState() => _BillEditorState();
}

class _BillEditorState extends State<BillEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.bill?.name);
  late final _amount = TextEditingController(
    text: switch (widget.bill) {
      final bill? => amountInput(bill.amount),
      null => '',
    },
  );
  late var _categoryId = widget.bill?.categoryId;
  late var _repeat = widget.bill?.repeat ?? BillRepeat.monthly;
  late var _date = widget.bill?.dueDate;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = widget.presenters.bills.today;
    final initial = _date ?? today;
    final first = DateTime(today.year - 1), last = DateTime(today.year + 10);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(first) ? initial : first,
      lastDate: initial.isAfter(last) ? initial : last,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.bills.save(
      BillDraft(
        name: _name.text,
        categoryId: _categoryId!,
        amount: minorUnits(_amount.text)!,
        repeat: _repeat,
        dueDate: _date,
      ),
      bill: widget.bill,
    );
    if (saved && mounted) Navigator.pop(context, false);
  }

  Future<void> _delete(Bill bill) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this bill?',
      message: 'Past payments stay in your transactions.',
    );
    if (!confirmed || !mounted) return;
    final deleted = await widget.presenters.bills.delete(bill.id);
    if (deleted && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.bills,
    builder: (context, state) {
      final bill = widget.bill;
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
                bill == null ? 'New bill' : 'Edit bill',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('bill name'),
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: BillInputRules.name,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('bill amount'),
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  helperText: 'You can change it each time you pay',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: BillInputRules.amount,
              ),
              const SizedBox(height: 16),
              _categoryField(),
              const SizedBox(height: 16),
              DropdownButtonFormField<BillRepeat>(
                isExpanded: true,
                initialValue: _repeat,
                decoration: const InputDecoration(labelText: 'Repeats'),
                items: [
                  for (final repeat in BillRepeat.values)
                    DropdownMenuItem(value: repeat, child: Text(repeat.label)),
                ],
                onChanged: (value) => _repeat = value!,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                label: Text(switch (_date) {
                  final date? => 'Due ${dayLabel(date)}',
                  null => 'Choose the next due date',
                }),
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
              if (bill != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(bill),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete bill'),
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
      final categories = state.ofType(EntryType.expense);
      if (categories.isEmpty) {
        if (state.loading) return const LinearProgressIndicator();
        return Row(
          children: [
            Expanded(
              child: Text(
                state.loadError ?? 'Add an expense category in Settings first.',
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
      return DropdownButtonFormField<String>(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('category ${ids.join()}'),
        isExpanded: true,
        initialValue: ids.contains(_categoryId) ? _categoryId : null,
        decoration: const InputDecoration(labelText: 'Category'),
        items: [
          for (final category in categories)
            DropdownMenuItem(
              value: category.id,
              child: Text(category.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => _categoryId = value,
        validator: BillInputRules.categoryId,
      );
    },
  );
}
