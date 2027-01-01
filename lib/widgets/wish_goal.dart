import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/savings/presenter/savings_presenter.dart';
import 'goal_progress.dart';
import 'updated_line.dart';

/// The savings goal of a wishlist item, or a button to start one.
class WishGoal extends StatelessWidget {
  final SavingsState state;
  final String wishId, currency;
  final DateTime today;
  final VoidCallback onStart, onRetry;
  final ValueChanged<SavingsGoal> onOpen;
  const WishGoal({
    super.key,
    required this.state,
    required this.wishId,
    required this.currency,
    required this.today,
    required this.onStart,
    required this.onOpen,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (state.goals == null) {
      if (state.loadError == null) return const SizedBox.shrink();
      return Row(
        children: [
          const Expanded(child: Text('Could not load your savings.')),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      );
    }
    final goal = state.goalFor(wishId);
    if (goal == null) {
      if (state.fromCopy) return const SizedBox.shrink();
      return OutlinedButton.icon(
        onPressed: state.saving ? null : onStart,
        icon: const Icon(AppIcons.piggyBankFill, size: 18),
        label: const Text('Save for this'),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(goal),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Saving for this',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(AppIcons.caretRight),
                ],
              ),
              const SizedBox(height: 8),
              GoalProgress(goal: goal, currency: currency, today: today),
              if (state.updatedAt case final at? when state.stale)
                UpdatedLine(at: at, today: today),
            ],
          ),
        ),
      ),
    );
  }
}
