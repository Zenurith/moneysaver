import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';

/// A thin bar with the share of a debt that is cleared, from 0 to 1.
class DebtProgressBar extends StatelessWidget {
  final double progress;
  const DebtProgressBar(this.progress, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${(progress * 100).floor()}% cleared',
    child: ExcludeSemantics(
      child: LinearProgressIndicator(
        value: progress,
        minHeight: 4,
        color: context.colors.positive,
        backgroundColor: context.colors.outline,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}
