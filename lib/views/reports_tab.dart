import 'package:material_ui/material_ui.dart';

import '../widgets/empty_state.dart';

class ReportsTab extends StatelessWidget {
  const ReportsTab({super.key});

  @override
  Widget build(BuildContext context) => const EmptyState(
    icon: Icons.bar_chart_rounded,
    title: 'No reports yet',
    message: 'Your spending trends will appear here.',
  );
}
