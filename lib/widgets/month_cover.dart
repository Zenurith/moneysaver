import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../features/overview/model/month_summary.dart';
import '../models/finance.dart';

/// What is left of the month on a coloured surface, with the income and
/// spending it comes from in ruled lines.
class MonthCover extends StatelessWidget {
  static const _wide = 560.0;
  final MonthSummary summary;
  final String currency;
  const MonthCover({super.key, required this.summary, required this.currency});

  @override
  Widget build(BuildContext context) => Container(
    // The last ruled line brings some space of its own.
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
    decoration: BoxDecoration(
      color: context.colors.cover,
      borderRadius: BorderRadius.circular(cardRadius),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _left(context),
                const SizedBox(height: 20),
                _lines(context),
              ],
            )
          : Row(
              children: [
                Expanded(child: _left(context)),
                const SizedBox(width: 48),
                Expanded(child: _lines(context)),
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
                style: TextStyle(color: context.colors.onCoverMuted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  money(summary.left.abs(), currency),
                  style: Theme.of(context).textTheme.headlineLarge
                      ?.copyWith(color: context.colors.onCover),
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
              color: context.colors.onCover,
              backgroundColor: context.colors.coverLine,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${spending * 100 ~/ income}% of income spent',
            style: TextStyle(
              color: context.colors.onCover,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  Widget _lines(BuildContext context) => Column(
    children: [
      Divider(color: context.colors.coverLine),
      _line(context, 'Income', AppIcons.arrowDownLeft, summary.income),
      Divider(color: context.colors.coverLine),
      _line(context, 'Spending', AppIcons.arrowUpRight, summary.spending),
    ],
  );

  Widget _line(BuildContext context, String label, IconData icon, int value) =>
      MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 16, color: context.colors.onCoverMuted),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: context.colors.onCoverMuted)),
              const SizedBox(width: 16),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    money(value, currency),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: context.colors.onCover,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
