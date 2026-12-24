import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/savings/presenter/savings_presenter.dart';
import '../models/finance.dart';
import 'feature_tile.dart';

/// Opens the savings goals and sums them up.
class SavingsCard extends StatelessWidget {
  final SavingsState state;
  final String currency;
  final VoidCallback onTap;
  const SavingsCard({
    super.key,
    required this.state,
    required this.currency,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final goals = state.goals;
    return FeatureTile(
      color: periwinkle,
      icon: Icons.savings_rounded,
      title: 'Savings goals',
      message: goals == null
          ? state.loadError == null
                ? 'Loading…'
                : 'Could not load. Tap to try again.'
          : goals.isEmpty
          ? 'Set your first goal'
          : '${money(state.totalSaved, currency)} saved in '
                '${goals.length} ${goals.length == 1 ? 'goal' : 'goals'}',
      onTap: onTap,
    );
  }
}
