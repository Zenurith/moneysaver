import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../features/savings/presenter/savings_presenter.dart';
import '../models/finance.dart';
import 'updated_line.dart';

/// Opens the savings goals and sums them up.
class SavingsCard extends StatelessWidget {
  final SavingsState state;
  final String currency;
  final DateTime today;
  final VoidCallback onTap;
  const SavingsCard({
    super.key,
    required this.state,
    required this.currency,
    required this.today,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final goals = state.goals;
    return Card(
      color: colors.savingsFill,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(AppIcons.piggyBankFill, color: colors.onSavings),
        title: Text('Savings goals', style: TextStyle(color: colors.onSavings)),
        subtitle: Text(
          withUpdated(
            context,
            goals == null
                ? state.loadError == null
                      ? 'Loading…'
                      : 'Could not load. Tap to try again.'
                : goals.isEmpty
                ? 'Set your first goal'
                : '${money(state.totalSaved, currency)} saved in '
                      '${goals.length} ${goals.length == 1 ? 'goal' : 'goals'}',
            at: state.stale ? state.updatedAt : null,
            today: today,
          ),
          style: TextStyle(color: colors.onSavings),
        ),
        trailing: Icon(AppIcons.caretRight, color: colors.onSavings),
        onTap: onTap,
      ),
    );
  }
}
