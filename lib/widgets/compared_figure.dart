import 'package:material_ui/material_ui.dart';

/// One figure as it is now and after a change, side by side.
class ComparedFigure extends StatelessWidget {
  final String title, now, afterLabel, after;
  final String? explanation;
  const ComparedFigure({
    super.key,
    required this.title,
    required this.now,
    required this.afterLabel,
    required this.after,
    this.explanation,
  });

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    Widget value(String label, String amount) => Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: styles.bodySmall),
            const SizedBox(height: 4),
            Text(amount, style: styles.titleMedium),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: styles.titleMedium),
          if (explanation case final text?) ...[
            const SizedBox(height: 4),
            Text(text, style: styles.bodySmall),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              value('Now', now),
              const SizedBox(width: 12),
              value(afterLabel, after),
            ],
          ),
        ],
      ),
    );
  }
}
