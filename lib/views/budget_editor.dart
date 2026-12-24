import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/budgets/model/budget.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';

/// Opens the editor and confirms the change once it is saved.
Future<void> showBudgetEditor(
  BuildContext context,
  AppPresenters presenters, [
  Budget? budget,
]) async {
  final messenger = ScaffoldMessenger.of(context);
  presenters.budgets.beginEditing();
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => BudgetEditor(presenters: presenters, budget: budget),
  );
  if (message != null && context.mounted) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Bottom sheet for adding a budget, or editing and deleting [budget].
class BudgetEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Budget? budget;
  const BudgetEditor({super.key, required this.presenters, this.budget});

  @override
  State<BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends State<BudgetEditor> {
  /// Stands for the overall budget; null means nothing is chosen yet.
  static const _allSpending = '';
  final _form = GlobalKey<FormState>();
  late final _limit = TextEditingController(
    text: switch (widget.budget) {
      final budget? => amountInput(budget.limit),
      null => '',
    },
  );
  late final _threshold = TextEditingController(
    text: '${widget.budget?.alertThreshold ?? 80}',
  );
  String? _choice;

  @override
  void dispose() {
    _limit.dispose();
    _threshold.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final budget = widget.budget;
    final saved = await widget.presenters.budgets.save(
      id: budget?.id,
      categoryId: budget != null
          ? budget.categoryId
          : _choice == _allSpending
          ? null
          : _choice,
      limit: minorUnits(_limit.text)!,
      alertThreshold: int.parse(_threshold.text.trim()),
    );
    if (saved && mounted) Navigator.pop(context, 'Budget saved');
  }

  Future<void> _delete(Budget budget) async {
    if (!await confirmDelete(context, 'Delete this budget?')) return;
    if (!mounted) return;
    final deleted = await widget.presenters.budgets.delete(budget.id);
    if (deleted && mounted) Navigator.pop(context, 'Budget deleted');
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.budgets,
    builder: (context, state) {
      final budget = widget.budget;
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
                budget == null ? 'New budget' : 'Edit budget',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (budget != null) _nameOf(budget),
                  monthLabel(state.month),
                ].join(' · '),
              ),
              const SizedBox(height: 20),
              if (budget == null) ...[
                _categoryField(),
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const ValueKey('limit'),
                controller: _limit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Monthly limit',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: BudgetInputRules.limit,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('threshold'),
                controller: _threshold,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Warn me at',
                  helperText: 'Percentage of the limit',
                  suffixText: '%',
                ),
                validator: BudgetInputRules.alertThreshold,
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
              if (budget != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(budget),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete budget'),
                ),
            ],
          ),
        ),
      );
    },
  );

  String _nameOf(Budget budget) => budget.categoryId == null
      ? 'All spending'
      : widget.presenters.categories.state.categories
                .where((c) => c.id == budget.categoryId)
                .firstOrNull
                ?.name ??
            'Category';

  Widget _categoryField() => PresenterBuilder(
    presenter: widget.presenters.categories,
    builder: (context, categories) {
      final used = {
        for (final item in widget.presenters.budgets.state.budgets ?? const [])
          item.budget.categoryId ?? _allSpending,
      };
      final choices = {
        _allSpending: 'All spending',
        for (final category in categories.ofType(EntryType.expense))
          category.id: category.name,
      }..removeWhere((id, _) => used.contains(id));
      return DropdownButtonFormField<String>(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('category ${choices.keys.join()}'),
        isExpanded: true,
        initialValue: choices.containsKey(_choice) ? _choice : null,
        decoration: InputDecoration(
          labelText: 'Budget for',
          helperText: choices.isEmpty ? 'Everything has a budget' : null,
        ),
        items: [
          for (final MapEntry(key: id, value: name) in choices.entries)
            DropdownMenuItem(
              value: id,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => _choice = value,
        validator: (value) =>
            value == null ? 'Choose what the budget is for' : null,
      );
    },
  );
}
