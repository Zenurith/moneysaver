import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/forecast/model/cash_forecast.dart';
import '../features/forecast/presenter/cash_forecast_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';

/// An estimate of the money left at the end of this month and the next.
class CashForecastScreen extends StatelessWidget {
  final AppPresenters presenters;
  const CashForecastScreen({super.key, required this.presenters});

  CashForecastPresenter get _presenter => presenters.forecast;

  String _money(int amount) =>
      money(amount, presenters.auth.state.account?.currency ?? '');

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Cash forecast')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _presenter.reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: pagePadding(context),
            children: _content(context, state),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, CashForecastState state) {
    if (state.error case final error?) {
      return [
        Row(
          children: [
            Expanded(child: Text(error)),
            TextButton(
              onPressed: _presenter.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      ];
    }
    if (state.forecast case final forecast?) {
      return [
        _summary(context, forecast),
        const SizedBox(height: 16),
        _month(context, forecast.thisMonth, current: true),
        const SizedBox(height: 16),
        _month(context, forecast.nextMonth),
        const SizedBox(height: 16),
        Text(
          'This is an estimate. What is usual comes from your last 3 full '
          'months, or fewer if you started later. It does not know on which '
          'day your income arrives. Money set aside in savings goals is '
          'included.',
          style: TextStyle(color: context.colors.mutedInk),
        ),
      ];
    }
    return [
      switch (state.needs) {
        ForecastNeeds.accounts => const EmptyState(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Add a money account first',
          message:
              'The forecast starts from what you have now. Add your bank, cash '
              'or e-wallet under Money accounts.',
        ),
        ForecastNeeds.history => const EmptyState(
          icon: Icons.calendar_month_rounded,
          title: 'Not enough recorded yet',
          message:
              'The forecast learns from your past months. It appears once you '
              'have a full month recorded.',
        ),
        null => const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      },
    ];
  }

  Widget _summary(BuildContext context, CashForecast forecast) {
    final colors = context.colors, short = forecast.short;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  short == null
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 20,
                  color: short == null ? colors.positive : colors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    short == null
                        ? 'You should have enough'
                        : 'You could run short',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              short == null
                  ? 'About ${_money(forecast.nextMonth.end)} left at the end of '
                        '${monthLabel(forecast.nextMonth.month)}.'
                  : 'About ${_money(-short.end)} too little by the end of '
                        '${monthLabel(short.month)}.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _month(
    BuildContext context,
    ForecastMonth month, {
    bool current = false,
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            current
                ? 'Rest of ${monthLabel(month.month)}'
                : monthLabel(month.month),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _row(current ? 'You have now' : 'At the start', _money(month.start)),
          _row(
            current ? 'Usual income still to come' : 'Usual income',
            '+${_money(month.income)}',
          ),
          _row('Bills due', '-${_money(month.bills)}'),
          _row('Usual spending', '-${_money(month.spending)}'),
          const Divider(height: 24),
          _row('Left at the end', _money(month.end), strong: true),
        ],
      ),
    ),
  );

  Widget _row(String label, String amount, {bool strong = false}) {
    final style = strong ? const TextStyle(fontWeight: FontWeight.w600) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(amount, style: style),
            ),
          ),
        ],
      ),
    );
  }
}
