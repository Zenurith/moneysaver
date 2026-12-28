import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';

/// Opens the editor. Returns whether the goal was deleted.
Future<bool> showGoalEditor(
  BuildContext context,
  AppPresenters presenters, [
  SavingsGoal? goal,
]) async {
  presenters.savings.beginEditing();
  final deleted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => GoalEditor(presenters: presenters, goal: goal),
  );
  return deleted ?? false;
}

/// Bottom sheet for adding a goal, or editing and deleting [goal]. Closes with
/// true after deleting and false after saving.
class GoalEditor extends StatefulWidget {
  final AppPresenters presenters;
  final SavingsGoal? goal;
  const GoalEditor({super.key, required this.presenters, this.goal});

  @override
  State<GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<GoalEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.goal?.name);
  late final _target = TextEditingController(
    text: switch (widget.goal) {
      final goal? => amountInput(goal.target),
      null => '',
    },
  );
  late var _date = widget.goal?.targetDate;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = widget.presenters.savings.today;
    final date = _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: date ?? today,
      firstDate: date != null && date.isBefore(today) ? date : today,
      lastDate: DateTime(today.year + 50, 12, 31),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.savings.saveGoal(
      SavingsGoalDraft(
        name: _name.text,
        target: minorUnits(_target.text)!,
        targetDate: _date,
      ),
      id: widget.goal?.id,
    );
    if (saved && mounted) Navigator.pop(context, false);
  }

  Future<void> _delete(SavingsGoal goal) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this goal?',
      message: 'Its history is deleted too. This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    final deleted = await widget.presenters.savings.deleteGoal(goal.id);
    if (deleted && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.savings,
    builder: (context, state) {
      final goal = widget.goal;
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
                goal == null ? 'New goal' : 'Edit goal',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('goal name'),
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What are you saving for?',
                ),
                validator: SavingsInputRules.name,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('target'),
                controller: _target,
                // The database keeps it equal to the price.
                enabled: goal?.wishId == null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Target amount',
                  helperText: goal?.wishId == null
                      ? null
                      : 'Follows the price on your wishlist',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: SavingsInputRules.amount,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(AppIcons.calendarBlank, size: 18),
                      label: Text(switch (_date) {
                        final date? => dayLabel(date),
                        null => 'Target date (optional)',
                      }),
                    ),
                  ),
                  if (_date != null)
                    IconButton(
                      tooltip: 'Remove date',
                      onPressed: () => setState(() => _date = null),
                      icon: const Icon(AppIcons.x),
                    ),
                ],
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
              if (goal != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(goal),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete goal'),
                ),
            ],
          ),
        ),
      );
    },
  );
}
