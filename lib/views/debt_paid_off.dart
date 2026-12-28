import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/debts/model/debt.dart';
import '../models/finance.dart';
import 'celebration_screen.dart';
import 'debt_screen.dart';

/// Celebrates that [debt] is paid off, and offers to end its bill.
Future<void> showDebtPaidOff(
  BuildContext context,
  AppPresenters presenters,
  Debt debt,
) {
  presenters.bills.beginEditing();
  return showCelebration(
    context,
    title: 'Debt paid off',
    amount: money(
      debt.startedOwed,
      presenters.auth.state.account?.currency ?? '',
    ),
    caption: 'cleared for ${debt.name}',
    actions: _EndBill(presenters: presenters, debt: debt),
  );
}

class _EndBill extends StatelessWidget {
  final AppPresenters presenters;
  final Debt debt;
  const _EndBill({required this.presenters, required this.debt});

  Future<void> _end(BuildContext context, String billId) async {
    final ended = await presenters.bills.end(billId);
    if (ended && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.bills,
    builder: (context, state) {
      final bill = activeBillOf(debt, state.bills);
      if (bill == null) {
        return CoverButton(
          label: 'Done',
          onPressed: () => Navigator.pop(context),
        );
      }
      final text = TextStyle(color: context.colors.onCover);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Its bill ${bill.name} is still active. Ending it stops the '
            'reminders and keeps its past payments.',
            textAlign: TextAlign.center,
            style: text,
          ),
          if (state.error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(error, textAlign: TextAlign.center, style: text),
              ),
            ),
          const SizedBox(height: 16),
          CoverButton(
            label: state.saving ? 'One moment…' : 'End its bill',
            onPressed: state.saving ? null : () => _end(context, bill.id),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.colors.onCover,
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Not now'),
          ),
        ],
      );
    },
  );
}
