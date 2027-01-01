import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../features/debts/presenter/debt_presenter.dart';
import '../models/finance.dart';
import 'updated_line.dart';

/// Opens the debt planner, and says what is owed and when it ends.
class DebtsCard extends StatelessWidget {
  final DebtState state;
  final String currency;
  final DateTime today;
  final DateTime Function(int count) monthAfter;
  final VoidCallback onTap;
  const DebtsCard({
    super.key,
    required this.state,
    required this.currency,
    required this.today,
    required this.monthAfter,
    required this.onTap,
  });

  String get _message {
    final debts = state.debts;
    if (debts == null) {
      return state.loadError == null
          ? 'Loading…'
          : 'Could not load. Tap to try again.';
    }
    if (debts.isEmpty) return 'See when you could be debt-free';
    if (state.unpaid.isEmpty) return 'You are debt-free';
    final owed =
        '${state.estimated ? 'About ' : ''}'
        '${money(state.totalOwed, currency)} owed';
    final months = state.plan.months;
    // A date that leaves out some debts would be misleading here.
    return months == null || state.hasUnplanned
        ? owed
        : '$owed, debt-free in ${monthLabel(monthAfter(months))}';
  }

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(AppIcons.trendDown),
      title: const Text('Debts'),
      subtitle: Text(
        withUpdated(
          context,
          _message,
          at: state.stale ? state.updatedAt : null,
          today: today,
        ),
      ),
      trailing: const Icon(AppIcons.caretRight),
      onTap: onTap,
    ),
  );
}
