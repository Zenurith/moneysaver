import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/overview/model/month_summary.dart';
import '../models/finance.dart';

/// What is left of the month on a passbook cover, with the income and spending
/// it comes from in ruled lines.
class MonthCover extends StatelessWidget {
  static const _wide = 560.0;
  final MonthSummary summary;
  final String currency;
  const MonthCover({super.key, required this.summary, required this.currency});

  @override
  Widget build(BuildContext context) => Container(
    // The last ruled line brings some space of its own.
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    decoration: BoxDecoration(
      color: cover,
      borderRadius: BorderRadius.circular(cardRadius),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_left(context), const SizedBox(height: 20), _lines()],
            )
          : Row(
              children: [
                Expanded(child: _left(context)),
                const SizedBox(width: 48),
                Expanded(child: _lines()),
              ],
            ),
    ),
  );

  Widget _left(BuildContext context) {
    final income = summary.income, spending = summary.spending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary.left < 0 ? 'Overspent by' : 'Left over',
                style: const TextStyle(color: onCoverMuted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  money(summary.left.abs(), currency),
                  style: Theme.of(context).textTheme.headlineLarge
                      ?.copyWith(color: onCover),
                ),
              ),
            ],
          ),
        ),
        // Without income there is nothing to measure spending against.
        if (income > 0) ...[
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: (spending / income).clamp(0, 1).toDouble(),
              minHeight: 4,
              color: onCover,
              backgroundColor: coverLine,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${spending * 100 ~/ income}% of income spent',
            style: const TextStyle(color: onCoverMuted, fontSize: 13),
          ),
        ],
      ],
    );
  }

  Widget _lines() => Column(
    children: [
      const Divider(color: coverLine),
      _line('Income', Icons.south_west_rounded, summary.income),
      const Divider(color: coverLine),
      _line('Spending', Icons.north_east_rounded, summary.spending),
    ],
  );

  Widget _line(String label, IconData icon, int value) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 16, color: onCoverMuted),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: onCoverMuted)),
          const SizedBox(width: 16),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                money(value, currency),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: onCover,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
