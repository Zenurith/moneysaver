import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/bills/model/bill_repository.dart';
import '../features/bills/presenter/bill_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/ruled_card.dart';
import '../widgets/show_problem.dart';
import '../widgets/updated_line.dart';
import 'bill_editor.dart';
import 'bill_payment_editor.dart';

/// The bill opened in the presenter, with its payments.
class BillScreen extends StatelessWidget {
  final AppPresenters presenters;
  const BillScreen({super.key, required this.presenters});

  BillPresenter get _presenter => presenters.bills;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  Future<void> _edit(BuildContext context, Bill bill) async {
    final deleted = await showBillEditor(context, presenters, bill);
    if (deleted && context.mounted) Navigator.pop(context);
  }

  Future<void> _undo(BuildContext context, BillPayment payment) async {
    final confirmed = await confirmDelete(
      context,
      'Undo this payment?',
      message:
          'Its transaction is deleted, and the bill is due on '
          '${dayLabel(payment.dueDate)} again.',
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
    presenter: _presenter,
    builder: (context, state) {
      final bill = state.openBill;
      return Scaffold(
        appBar: AppBar(
          title: Text(bill?.name ?? 'Bill'),
          actions: [
            if (bill != null && !state.fromCopy)
              IconButton(
                tooltip: 'Edit bill',
                onPressed: () => _edit(context, bill),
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
              children: bill == null
                  ? const [Text('This bill no longer exists.')]
                  : _content(context, state, bill),
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _content(BuildContext context, BillState state, Bill bill) => [
    if (state.updatedAt case final at? when state.stale)
      UpdatedLine(at: at, today: _presenter.today),
    _summary(context, bill),
    if (bill.dueDate != null && !state.fromCopy) ...[
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => showBillPaymentEditor(context, presenters, bill),
        icon: const Icon(AppIcons.check),
        label: const Text('Mark as paid'),
      ),
    ],
    const SizedBox(height: 24),
    Text('Payments', style: Theme.of(context).textTheme.titleLarge),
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
      if (payments.isEmpty)
        const Text('No payments yet.')
      else
        RuledCard(
          children: [
            for (final (i, payment) in payments.indexed)
              ListTile(
                title: Text(switch (payment.amount) {
                  final amount? => money(amount, _currency),
                  null => 'Transaction deleted',
                }),
                subtitle: Text(
                  [
                    if (payment.paidOn case final date?)
                      'Paid ${dayLabel(date)}',
                    'Due ${dayLabel(payment.dueDate)}',
                  ].join('\n'),
                ),
                // Undone one at a time, so due dates go back in order.
                trailing: i > 0
                    ? null
                    : TextButton(
                        onPressed: state.saving
                            ? null
                            : () => _undo(context, payment),
                        child: const Text('Undo'),
                      ),
              ),
          ],
        ),
      if (payments.length == BillRepository.maxPayments)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Showing the latest ${BillRepository.maxPayments}.'),
        ),
    ] else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];

  Widget _summary(BuildContext context, Bill bill) {
    final date = bill.dueDate;
    // Colour always comes with an icon and words.
    final (color, icon, message) = switch (bill.status(_presenter.today)) {
      BillStatus.overdue => (
        Theme.of(context).colorScheme.error,
        AppIcons.warningCircle,
        'Overdue since ${dayLabel(date!)}',
      ),
      BillStatus.dueSoon => (
        context.colors.warning,
        AppIcons.clock,
        'Due ${dayLabel(date!)}',
      ),
      BillStatus.later => (
        context.colors.positive,
        AppIcons.clock,
        'Due ${dayLabel(date!)}',
      ),
      BillStatus.paid => (
        context.colors.positive,
        AppIcons.checkCircle,
        'Paid',
      ),
      BillStatus.ended => (
        context.colors.mutedInk,
        AppIcons.calendarX,
        'Ended. To start it again, edit it and choose a due date.',
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                money(bill.amount, _currency),
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              bill.repeat.label,
              style: TextStyle(color: context.colors.mutedInk),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(message)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
