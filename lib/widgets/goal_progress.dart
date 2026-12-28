import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../features/savings/model/savings_goal.dart';
import '../models/finance.dart';
import 'amount_of.dart';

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
        AmountOf(goal.saved, goal.target, currency),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: (goal.saved / goal.target).clamp(0, 1).toDouble(),
            minHeight: 4,
            color: context.colors.positive,
            backgroundColor: context.colors.outline,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Colour always comes with an icon and words.
            Icon(
              goal.reached
                  ? AppIcons.checkCircle
                  : late
                  ? AppIcons.warning
                  : AppIcons.flag,
              size: 16,
              color: late ? context.colors.warning : context.colors.positive,
            ),
            const SizedBox(width: 8),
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
              style: TextStyle(color: context.colors.mutedInk),
            ),
          ),
      ],
    );
  }
}
