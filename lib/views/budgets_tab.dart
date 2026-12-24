import 'package:material_ui/material_ui.dart';

import '../widgets/empty_state.dart';

class BudgetsTab extends StatelessWidget {
  const BudgetsTab({super.key});

  @override
  Widget build(BuildContext context) => const EmptyState(
    icon: Icons.donut_large_rounded,
    title: 'No budgets yet',
    message: 'Your monthly limits will appear here.',
  );
}
