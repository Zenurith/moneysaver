import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/reports/model/report.dart';
import '../models/finance.dart';

/// Income and spending side by side for each month. Tap or hover over a month
/// for its amounts; the screen also lists them below the chart.
///
/// The two colours are at least 3:1 against the card and each other, so they
/// differ in lightness and not only in hue.
class IncomeSpendingChart extends StatelessWidget {
  static const _height = 180.0, _axisWidth = 44.0, _labelHeight = 24.0;

  /// Room for the upper half of the top axis label.
  static const _headroom = 8.0;

  final List<ReportMonth> months;
  final String currency;
  const IncomeSpendingChart({
    super.key,
    required this.months,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final largest = months.fold(
      0,
      (top, month) => max(top, max(month.income, month.spending)),
    );
    final step = chartStep(largest);
    final gaps = max(1, (largest / step).ceil());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            _LegendItem(color: context.colors.positive, label: 'Income'),
            _LegendItem(color: context.colors.spending, label: 'Spending'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: _headroom + _height + _labelHeight,
          child: Stack(
            children: [
              for (var i = 0; i <= gaps; i++)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _labelHeight + _height * i / gaps - 8,
                  height: 16,
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        SizedBox(
                          width: _axisWidth - 8,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              NumberFormat.compact().format(step * i / 100),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.colors.mutedInk,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Divider(
                            height: 1,
                            color: context.colors.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned.fill(
                left: _axisWidth,
                top: _headroom,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final month in months)
                      Expanded(child: _group(context, month, step * gaps)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, ReportMonth month, int top) {
    Widget bar(int value, Color color) => Flexible(
      child: Container(
        height: value == 0 ? 0 : max(2, _height * value / top),
        constraints: const BoxConstraints(maxWidth: 20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      message:
          '${monthLabel(month.month)}\n'
          'Income ${money(month.income, currency)}\n'
          'Spending ${money(month.spending, currency)}',
      // Transparent, so the whole column responds and not only the bars.
      child: ColoredBox(
        color: Colors.transparent,
        child: Column(
          children: [
            SizedBox(
              height: _height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    bar(month.income, context.colors.positive),
                    const SizedBox(width: 2),
                    bar(month.spending, context.colors.spending),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: _labelHeight,
              child: ExcludeSemantics(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      // A single letter when twelve months share the width.
                      DateFormat(months.length > 6 ? 'MMMMM' : 'MMM')
                          .format(month.month),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.mutedInk,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 8),
      Text(label),
    ],
  );
}
