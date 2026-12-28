import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/reports/model/report.dart';
import '../features/reports/presenter/report_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import '../widgets/income_spending_chart.dart';
import '../widgets/section_card.dart';
import '../widgets/spending_bars.dart';

class ReportsTab extends StatelessWidget {
  final AppPresenters presenters;
  const ReportsTab({super.key, required this.presenters});

  String get _currency => presenters.auth.state.account?.currency ?? '';

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.categories,
    builder: (context, categories) => PresenterBuilder(
      presenter: presenters.reports,
      builder: (context, state) => RefreshIndicator(
        onRefresh: presenters.reports.reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final count in ReportPresenter.periods)
                  ButtonSegment(value: count, label: Text('$count months')),
              ],
              selected: {state.monthCount},
              onSelectionChanged: (value) =>
                  presenters.reports.showMonths(value.single),
            ),
            const SizedBox(height: 16),
            ..._content(context, state, {
              for (final category in categories.categories)
                category.id: category,
            }),
          ],
        ),
      ),
    ),
  );

  List<Widget> _content(
    BuildContext context,
    ReportState state,
    Map<String, Category> categories,
  ) => [
    if (state.error case final error?)
      Row(
        children: [
          Expanded(child: Text(error)),
          TextButton(
            onPressed: presenters.reports.reload,
            child: const Text('Try again'),
          ),
        ],
      ),
    if (state.report case final report?)
      if (report.isEmpty)
        EmptyState(
          icon: AppIcons.chartBarFill,
          title: 'No reports yet',
          message: 'Nothing recorded in the last ${state.monthCount} months.',
        )
      else ...[
        _figures(context, report),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Income and spending',
          child: IncomeSpendingChart(
            months: report.months,
            currency: _currency,
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(title: 'Month by month', child: _months(context, report)),
        if (report.spendingByCategory.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Spending by category',
            child: SpendingBars(
              totals: report.spendingByCategory,
              categories: categories,
              currency: _currency,
            ),
          ),
        ],
      ]
    else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];

  Widget _figures(BuildContext context, Report report) {
    final average = report.averageSpending;
    final full = report.fullMonths.length;
    Widget figure(String label, String value, String note) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: context.colors.mutedInk)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          Text(
            note,
            style: TextStyle(color: context.colors.mutedInk, fontSize: 14),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 64,
          runSpacing: 20,
          children: [
            figure(
              report.left < 0 ? 'Overspent by' : 'Left over',
              money(report.left.abs(), _currency),
              'Over the last ${report.months.length} months, including this '
              'one',
            ),
            figure(
              'Average monthly spending',
              average == null ? 'Not yet' : money(average, _currency),
              average == null
                  ? 'Needs at least one full month'
                  : full == 1
                  ? 'Based on 1 full month'
                  : 'Based on $full full months',
            ),
          ],
        ),
      ),
    );
  }

  /// Newest first. Doubles as the chart's figures in text form.
  Widget _months(BuildContext context, Report report) => Column(
    children: [
      for (final (i, month) in report.months.reversed.indexed) ...[
        if (i > 0) const Divider(),
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        monthLabel(month.month),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        month.isEmpty
                            ? 'Nothing recorded'
                            : 'Income ${money(month.income, _currency)}\n'
                                  'Spending ${money(month.spending, _currency)}',
                        style: TextStyle(
                          color: context.colors.mutedInk,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!month.isEmpty) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          month.left < 0 ? 'Overspent' : 'Left over',
                          style: TextStyle(
                            color: context.colors.mutedInk,
                            fontSize: 14,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            money(month.left.abs(), _currency),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ],
  );
}
