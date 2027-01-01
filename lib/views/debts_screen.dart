import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/motion.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/debts/model/debt.dart';
import '../features/debts/presenter/debt_presenter.dart';
import '../models/finance.dart';
import '../widgets/compared_figure.dart';
import '../widgets/debt_progress_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/ruled_card.dart';
import '../widgets/status_line.dart';
import '../widgets/updated_line.dart';
import 'debt_editor.dart';
import 'debt_screen.dart';

/// When every debt ends, and what paying extra would change. Opened from the
/// Overview.
class DebtsScreen extends StatefulWidget {
  final AppPresenters presenters;
  const DebtsScreen({super.key, required this.presenters});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  final _extra = TextEditingController();
  String? _extraError;

  DebtPresenter get _presenter => widget.presenters.debts;
  String get _currency => widget.presenters.auth.state.account?.currency ?? '';
  String _money(int amount) => money(amount, _currency);
  String _month(int count) => monthLabel(_presenter.monthAfter(count));
  TextStyle get _muted => TextStyle(color: context.colors.mutedInk);

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  void _changeExtra(String text) {
    setState(() => _extraError = DebtInputRules.extra(text));
    _presenter.setExtra(minorUnitsOrZero(text) ?? 0);
  }

  void _open(Debt debt) {
    _presenter.openDebt(debt.id);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DebtScreen(presenters: widget.presenters),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Debts')),
      floatingActionButton: state.debts == null || state.fromCopy
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showDebtEditor(context, widget.presenters),
              icon: const Icon(AppIcons.plus),
              label: const Text('Add debt'),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _presenter.refreshPlanner,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Leaves room for the add button below the last row.
            padding: pagePadding(context, bottom: 96),
            children: _content(state),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(DebtState state) {
    final debts = state.debts;
    return [
      if (state.loadError case final error?)
        Row(
          children: [
            Expanded(child: Text(error)),
            TextButton(
              onPressed: _presenter.refreshPlanner,
              child: const Text('Try again'),
            ),
          ],
        ),
      if (state.updatedAt case final at? when state.stale)
        UpdatedLine(at: at, today: _presenter.today),
      if (debts == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (debts.isEmpty)
        const EmptyState(
          icon: AppIcons.trendDown,
          title: 'No debts yet',
          message:
              'Add a loan, a card or money you owe someone to see when you '
              'will be debt-free, and what paying extra would change.',
        )
      else ...[
        _summary(state),
        if (state.planned.isNotEmpty) ...[
          const SizedBox(height: 24),
          ..._extraPayment(state),
        ],
        if (state.unpaid.isNotEmpty)
          ..._section('Still owed', state.unpaid, state),
        if (state.paidOff.isNotEmpty)
          ..._section('Paid off', state.paidOff, state),
        if (state.planned.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'This is an estimate that starts with next month’s payments. It '
            'assumes that your payments and rates stay the same, and that you '
            'spend nothing more on your cards.',
            style: _muted,
          ),
        ],
      ],
    ];
  }

  Widget _summary(DebtState state) {
    final styles = Theme.of(context).textTheme;
    final owed =
        '${state.estimated ? 'About ' : ''}${_money(state.totalOwed)} owed '
        'in total';
    final endless = state.fasterPlan.endless;
    final months = state.fasterPlan.months;
    final (String? lead, String headline) = state.unpaid.isEmpty
        ? (null, 'You are debt-free')
        : state.planned.isEmpty
        ? ('You owe', _money(state.totalOwed))
        : months == null
        ? ('Debt-free', 'Not yet in sight')
        : ('Debt-free in', _month(months));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (lead != null) Text(lead, style: styles.bodyLarge),
                  AnimatedSwitcher(
                    duration: motion(context, 200),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: FittedBox(
                      key: ValueKey(headline),
                      fit: BoxFit.scaleDown,
                      child: Text(headline, style: styles.headlineLarge),
                    ),
                  ),
                ],
              ),
            ),
            if (state.planned.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(owed),
            ],
            for (final debt in endless) ...[
              const SizedBox(height: 12),
              _endless(debt, faster: state.faster),
            ],
            if (state.hasUnplanned) ...[
              const SizedBox(height: 12),
              Text(
                state.planned.isEmpty
                    ? 'Add a monthly payment to a debt to see when it ends.'
                    : 'Not counting debts without a monthly payment.',
                style: _muted,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _endless(Debt debt, {required bool faster}) => StatusLine(
    icon: AppIcons.warning,
    color: context.colors.warning,
    text: faster
        ? '${debt.name} still does not end within 50 years.'
        : endlessMessage(debt, _currency),
  );

  List<Widget> _extraPayment(DebtState state) {
    final months = state.fasterPlan.months, before = state.plan.months;
    return [
      Text(
        'What if you paid them off faster?',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('extra payment'),
        controller: _extra,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Extra each month',
          suffixText: _currency,
          errorText: _extraError,
        ),
        onChanged: _changeExtra,
      ),
      const SizedBox(height: 12),
      _realityCheck(state),
      if (state.canMoveFinished) ...[
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Move finished payments to the next debt'),
          subtitle: const Text(
            'When a debt ends, keep paying the same total each month.',
          ),
          value: state.moveFinished,
          onChanged: _presenter.setMoveFinished,
        ),
      ],
      if (state.faster) ...[
        const SizedBox(height: 16),
        if (state.planned.length > 1) ...[
          _firstDebt(state),
          const SizedBox(height: 16),
        ],
        RuledCard(
          children: [
            ComparedFigure(
              title: 'Debt-free',
              now: before == null ? 'Not in sight' : _month(before),
              afterLabel: 'With this',
              after: months == null ? 'Not in sight' : _month(months),
            ),
            if (state.planned.any((debt) => debt.rate > 0))
              ComparedFigure(
                title: 'Interest still to come',
                now: before == null
                    ? 'Keeps growing'
                    : _money(state.plan.interest),
                afterLabel: 'With this',
                after: months == null
                    ? 'Keeps growing'
                    : _money(state.fasterPlan.interest),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // Read out by screen readers whenever the amount changes it.
        Semantics(liveRegion: true, child: Text(_effect(state))),
      ],
    ];
  }

  /// What paying faster changes, in words.
  String _effect(DebtState state) {
    final before = state.plan.months, after = state.fasterPlan.months;
    final first = state.planned.first;
    final String result;
    if (after == null) {
      result = 'This is not enough to end every debt.';
    } else if (before == null) {
      result = 'With this, every debt would end.';
    } else {
      final sooner = before - after;
      final saved = state.plan.interest - state.fasterPlan.interest;
      final time = switch (sooner) {
        0 => 'Your last debt would end in the same month',
        1 => 'You would be debt-free 1 month sooner',
        _ => 'You would be debt-free $sooner months sooner',
      };
      result = saved > 0
          ? '$time, with ${_money(saved)} less interest.'
          : '$time.';
    }
    final note = state.extra == 0
        ? ''
        : first.interestIncluded
        ? ' Paying extra on ${first.name} may not save interest. Ask your '
              'lender.'
        : first.rate == 0
        ? ' ${first.name} has no interest to save.'
        : '';
    return '$result$note';
  }

  Widget _firstDebt(DebtState state) {
    final first = state.planned.first;
    final highest = state.planned.every((debt) => debt.rate <= first.rate);
    final next = !state.movesFinished
        ? 'Once it ends, the extra goes to the next debt.'
        : state.extra == 0
        ? 'Payments of finished debts go here first, then to the next debt.'
        : 'The extra and finished payments go here first, then to the next '
              'debt.';
    return DropdownButtonFormField<String>(
      // Rebuilt from scratch whenever the choices or the choice change.
      key: ValueKey(
        'first ${[for (final debt in state.planned) debt.id].join()}',
      ),
      isExpanded: true,
      initialValue: first.id,
      decoration: InputDecoration(
        labelText: 'Goes first to',
        helperText: first.rate > 0 && highest
            ? 'It has the highest interest rate. $next'
            : next,
        helperMaxLines: 4,
      ),
      items: [
        for (final debt in state.planned)
          DropdownMenuItem(
            value: debt.id,
            child: Text(debt.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (id) {
        if (id != null) _presenter.setFirst(id);
      },
    );
  }

  /// Compares the extra with what a usual month leaves.
  Widget _realityCheck(DebtState state) {
    final colors = context.colors;
    return switch (state.usual) {
      UsualMonthLoading() => const SizedBox.shrink(),
      UsualMonthFailed() => Text(
        'Your usual month could not be loaded, so check for yourself that you '
        'can spare this.',
        style: _muted,
      ),
      UsualMonthUnknown() => Text(
        'Once you have a full month with income recorded, this is compared '
        'with what your month usually leaves.',
        style: _muted,
      ),
      UsualMonthLeaves(:final amount) when amount <= 0 => StatusLine(
        icon: AppIcons.warning,
        color: colors.warning,
        text: 'Your month usually leaves nothing to spare.',
      ),
      UsualMonthLeaves(:final amount) when state.extra > amount => StatusLine(
        icon: AppIcons.warning,
        color: colors.warning,
        text: 'More than your month usually leaves, about ${_money(amount)}.',
      ),
      UsualMonthLeaves(:final amount) when state.extra > 0 => StatusLine(
        icon: AppIcons.checkCircle,
        color: colors.positive,
        text: 'Within what your month usually leaves, about ${_money(amount)}.',
      ),
      UsualMonthLeaves(:final amount) => Text(
        'Your month usually leaves about ${_money(amount)}.',
        style: _muted,
      ),
    };
  }

  List<Widget> _section(String title, List<Debt> debts, DebtState state) => [
    const SizedBox(height: 24),
    Text(title, style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    RuledCard(
      children: [
        for (final debt in debts)
          ListTile(
            leading: Icon(debtIcon(debt.kind)),
            title: Text(
              debt.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_details(debt, state)),
                if (debt.progress case final progress? when !debt.paidOff)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: DebtProgressBar(progress),
                  ),
              ],
            ),
            trailing: const Icon(AppIcons.caretRight),
            onTap: () => _open(debt),
          ),
      ],
    ),
  ];

  String _details(Debt debt, DebtState state) {
    if (debt.paidOff) {
      final bill = activeBillOf(debt, widget.presenters.bills.state.bills);
      return bill == null
          ? 'Nothing left to pay'
          : 'Its bill ${bill.name} is still active';
    }
    final payment = debt.monthlyPayment;
    final months = state.fasterPlan.endsAfter[debt.id];
    return [
      '${debt.estimated ? 'About ' : ''}${_money(debt.owed)} left',
      payment == null
          ? 'No monthly payment'
          : months == null
          ? 'No end in sight'
          : state.faster
          ? 'Ends ${_month(months)} if paid faster'
          : 'Ends ${_month(months)}',
    ].join('\n');
  }
}
