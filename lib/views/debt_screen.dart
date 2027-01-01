import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/debts/model/debt.dart';
import '../features/debts/model/debt_repository.dart';
import '../features/debts/presenter/debt_presenter.dart';
import '../models/finance.dart';
import '../widgets/amount_of.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/debt_progress_bar.dart';
import '../widgets/ruled_card.dart';
import '../widgets/show_problem.dart';
import '../widgets/status_line.dart';
import '../widgets/updated_line.dart';
import 'bill_editor.dart';
import 'bill_screen.dart';
import 'debt_balance_editor.dart';
import 'debt_editor.dart';
import 'debt_payment_editor.dart';

IconData debtIcon(DebtKind kind) => switch (kind) {
  DebtKind.loan => AppIcons.bankFill,
  DebtKind.card => AppIcons.creditCardFill,
  DebtKind.instalments => AppIcons.shoppingBagFill,
  DebtKind.person => AppIcons.userFill,
};

/// Why [debt] does not end, and the payment it needs.
String endlessMessage(Debt debt, String currency) {
  final payment = money(debt.monthlyPayment!, currency);
  final needed = money(DebtPlan.neededPayment(debt), currency);
  return debt.neverEnds
      ? 'At $payment a month, ${debt.name} never ends. It needs at least '
            '$needed a month.'
      : 'At $payment a month, ${debt.name} takes more than 50 years. It needs '
            'at least $needed a month.';
}

/// The bill of [debt], if it still has something due.
Bill? activeBillOf(Debt debt, List<Bill>? bills) => bills
    ?.where((bill) => bill.id == debt.billId && bill.dueDate != null)
    .firstOrNull;

/// The debt opened in the presenter, with its bill and payments.
class DebtScreen extends StatelessWidget {
  final AppPresenters presenters;
  const DebtScreen({super.key, required this.presenters});

  DebtPresenter get _presenter => presenters.debts;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  Future<void> _edit(BuildContext context, Debt debt) async {
    final deleted = await showDebtEditor(context, presenters, debt);
    if (deleted && context.mounted) Navigator.pop(context);
  }

  void _openBill(BuildContext context, Bill bill) {
    presenters.bills.openBill(bill.id);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BillScreen(presenters: presenters),
      ),
    );
  }

  Future<void> _endBill(BuildContext context, Bill bill) async {
    final ended = await presenters.bills.end(bill.id);
    final error = presenters.bills.state.error;
    if (!ended && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  Future<void> _undo(
    BuildContext context,
    Debt debt,
    DebtPayment payment,
  ) async {
    final confirmed = await confirmDelete(
      context,
      'Undo this payment?',
      message: [
        'Its transaction is deleted.',
        debt.counts(payment)
            ? 'What you owe goes up again.'
            : 'What you owe stays the same, because the balance you entered '
                  'already includes this payment.',
        if (payment.billId != null) 'Its bill is due again.',
      ].join(' '),
      action: 'Undo payment',
    );
    if (!confirmed) return;
    final undone = await _presenter.undoPayment(payment.id);
    final error = _presenter.state.error;
    if (!undone && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.bills,
    builder: (context, bills) => PresenterBuilder(
      presenter: _presenter,
      builder: (context, state) {
        final debt = state.openDebt;
        return Scaffold(
          appBar: AppBar(
            title: Text(debt?.name ?? 'Debt'),
            actions: [
              if (debt != null && !state.fromCopy)
                IconButton(
                  tooltip: 'Edit debt',
                  onPressed: () => _edit(context, debt),
                  icon: const Icon(AppIcons.pencilSimple),
                ),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _presenter.reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding(context),
                children: debt == null
                    ? const [Text('This debt no longer exists.')]
                    : _content(
                        context,
                        state,
                        debt,
                        bills.bills
                            ?.where((bill) => bill.id == debt.billId)
                            .firstOrNull,
                        canChangeBill: !bills.fromCopy,
                      ),
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _content(
    BuildContext context,
    DebtState state,
    Debt debt,
    Bill? bill, {
    required bool canChangeBill,
  }) {
    final titles = Theme.of(context).textTheme.titleLarge;
    final muted = TextStyle(color: context.colors.mutedInk);
    return [
      if (state.updatedAt case final at? when state.stale)
        UpdatedLine(at: at, today: _presenter.today),
      _summary(context, state, debt, bill, canChangeBill: canChangeBill),
      const SizedBox(height: 16),
      if (!debt.paidOff && !state.fromCopy) ...[
        FilledButton(
          onPressed: () => showDebtPaymentEditor(context, presenters, debt),
          child: const Text('Record payment'),
        ),
        const SizedBox(height: 8),
      ],
      if (!state.fromCopy)
        TextButton(
          onPressed: () => showDebtBalanceEditor(context, presenters, debt),
          child: const Text('Update balance'),
        ),
      const SizedBox(height: 24),
      Text('Paid through', style: titles),
      const SizedBox(height: 8),
      if (bill == null)
        Text(
          'No bill is linked. Edit this debt to add a monthly bill that '
          'reminds you to pay.',
          style: muted,
        )
      else
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(AppIcons.receiptFill),
            title: Text(
              bill.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                money(bill.amount, _currency),
                if (bill.dueDate case final date?) 'Due ${dayLabel(date)}',
                if (bill.ended) 'Ended',
              ].join('\n'),
            ),
            trailing: const Icon(AppIcons.caretRight),
            onTap: () => _openBill(context, bill),
          ),
        ),
      if (bill != null && bill.ended && !debt.paidOff) ...[
        const SizedBox(height: 8),
        Text(
          'This bill has ended, so it no longer reminds you to pay.',
          style: muted,
        ),
        if (canChangeBill)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => showBillEditor(context, presenters, bill),
              child: const Text('Choose a new due date'),
            ),
          ),
      ],
      const SizedBox(height: 24),
      Text('Payments', style: titles),
      const SizedBox(height: 4),
      Text(
        'Since you entered ${money(debt.enteredOwed, _currency)} on '
        '${dayLabel(debt.enteredOn)}',
        style: muted,
      ),
      const SizedBox(height: 8),
      if (state.loadError case final error?)
        Row(
          children: [
            Expanded(child: Text(error)),
            TextButton(
              onPressed: _presenter.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      if (state.payments case final payments?) ...[
        ..._payments(context, state, debt, payments),
        if (payments.length == DebtRepository.maxPayments)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Showing the latest ${DebtRepository.maxPayments}.'),
          ),
      ] else if (state.loading)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }

  /// The payments since the balance was entered, then the ones before it.
  List<Widget> _payments(
    BuildContext context,
    DebtState state,
    Debt debt,
    List<DebtPayment> payments,
  ) {
    final earlier = payments.where(debt.isEarlier).toList();
    final recent = payments.where((p) => !debt.isEarlier(p)).toList();
    Widget list(List<DebtPayment> some) => RuledCard(
      children: [
        for (final payment in some)
          ListTile(
            title: Text(money(payment.amount, _currency)),
            subtitle: Text(
              [
                '${payment.fromBill ? 'Bill' : 'Extra'} · '
                    'Paid ${dayLabel(payment.paidOn)}',
                if (!debt.isEarlier(payment) && !debt.counts(payment))
                  'Made before the balance, so not taken off',
              ].join('\n'),
            ),
            trailing: payment.canUndo(payments)
                ? TextButton(
                    onPressed: state.saving
                        ? null
                        : () => _undo(context, debt, payment),
                    child: const Text('Undo'),
                  )
                : null,
          ),
      ],
    );
    return [
      if (recent.isEmpty) const Text('No payments yet.') else list(recent),
      if (earlier.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text(
          'Balance updated on ${dayLabel(debt.enteredOn)}. It already includes '
          'these payments:',
          style: TextStyle(color: context.colors.mutedInk),
        ),
        const SizedBox(height: 8),
        list(earlier),
      ],
    ];
  }

  /// How far the debt has come since it was added.
  List<Widget> _progress(Debt debt, TextStyle muted) => [
    if (debt.progress case final progress?) ...[
      DebtProgressBar(progress),
      const SizedBox(height: 8),
      Wrap(
        children: [
          if (debt.estimated) Text('About ', style: muted),
          AmountOf(debt.cleared, debt.startedOwed, _currency),
          Text(' cleared', style: muted),
        ],
      ),
    ] else if (debt.cleared < 0)
      Text('${money(-debt.cleared, _currency)} more than when you added it'),
    // Without interest or new spending this would say the same again.
    if (debt.paid > 0 && debt.paid != debt.cleared)
      Text(
        'You have paid ${money(debt.paid, _currency)} since adding it',
        style: muted,
      ),
    const SizedBox(height: 12),
  ];

  Widget _summary(
    BuildContext context,
    DebtState state,
    Debt debt,
    Bill? bill, {
    required bool canChangeBill,
  }) {
    final colors = context.colors;
    final muted = TextStyle(color: colors.mutedInk);
    final payment = debt.monthlyPayment;
    final months = state.plan.endsAfter[debt.id];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    debt.estimated ? 'About this much left' : 'Left to pay',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      money(debt.owed, _currency),
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                debt.kind.label,
                if (payment != null) '${money(payment, _currency)} a month',
                if (debt.rate > 0) '${percentLabel(debt.rate)} interest a year',
                if (debt.interestIncluded) 'Interest already included',
              ].join(' · '),
              style: muted,
            ),
            const SizedBox(height: 12),
            if (!debt.paidOff) ..._progress(debt, muted),
            if (debt.paidOff) ...[
              StatusLine(
                icon: AppIcons.checkCircle,
                color: colors.positive,
                text: bill?.dueDate == null
                    ? 'Paid off'
                    : 'Paid off. Its bill ${bill!.name} is still active, so '
                          'end it if there is nothing more to pay.',
              ),
              if (canChangeBill && bill != null && bill.dueDate != null)
                TextButton(
                  onPressed: () => _endBill(context, bill),
                  child: const Text('End its bill'),
                ),
            ] else if (payment == null)
              const Text('Add a monthly payment to see when this ends.')
            else if (months == null)
              StatusLine(
                icon: AppIcons.warning,
                color: colors.warning,
                text: endlessMessage(debt, _currency),
              )
            else
              StatusLine(
                icon: AppIcons.calendarCheck,
                color: colors.positive,
                text: 'Ends ${monthLabel(_presenter.monthAfter(months))}',
              ),
            if (debt.estimated) ...[
              const SizedBox(height: 12),
              Text(
                debt.interest > 0
                    ? 'Includes about ${money(debt.interest, _currency)} of '
                          'estimated interest. Update the balance from your '
                          'statement now and then.'
                    : 'Estimated interest is added each month. Update the '
                          'balance from your statement now and then.',
                style: muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `450` gives `4.5%`.
String percentLabel(int rate) =>
    '${(rate / 100).toString().replaceFirst(RegExp(r'\.0$'), '')}%';
