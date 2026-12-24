import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/savings/model/savings_goal.dart';
import '../models/finance.dart';

/// How much of a goal is saved, with what is left and when it is due.
class GoalProgress extends StatelessWidget {
  final SavingsGoal goal;
  final String currency;
  final DateTime today;
  const GoalProgress({
    super.key,
    required this.goal,
    required this.currency,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final date = goal.targetDate;
    final monthly = goal.monthlyAmount(today);
    final late = goal.isLate(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${money(goal.saved, currency)} of ${money(goal.target, currency)}',
          style: const TextStyle(color: mutedInk),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: (goal.saved / goal.target).clamp(0, 1).toDouble(),
            minHeight: 8,
            color: green,
            backgroundColor: outline,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Colour always comes with an icon and words.
            Icon(
              goal.reached
                  ? Icons.check_circle_outline_rounded
                  : late
                  ? Icons.warning_amber_rounded
                  : Icons.flag_outlined,
              size: 16,
              color: late ? warning : green,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                goal.reached
                    ? 'Goal reached'
                    : '${money(goal.left, currency)} to go',
              ),
            ),
          ],
        ),
        if (date != null && !goal.reached)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              monthly == null
                  ? 'Was due ${dayLabel(date)}'
                  : 'Save ${money(monthly, currency)} a month to finish by '
                        '${dayLabel(date)}',
              style: const TextStyle(color: mutedInk),
            ),
          ),
      ],
    );
  }
}
