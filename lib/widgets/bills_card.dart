import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../features/bills/model/bill.dart';
import '../features/bills/presenter/bill_presenter.dart';
import '../models/finance.dart';
import 'updated_line.dart';

/// Opens the bills and says what needs paying.
class BillsCard extends StatelessWidget {
  final BillState state;
  final String currency;
  final DateTime today;
  final VoidCallback onTap;
  const BillsCard({
    super.key,
    required this.state,
    required this.currency,
    required this.today,
    required this.onTap,
  });

  String get _message {
    final bills = state.bills;
    if (bills == null) {
      return state.loadError == null
          ? 'Loading…'
          : 'Could not load. Tap to try again.';
    }
    if (bills.isEmpty) return 'Add rent, phone or subscriptions';
    String sum(List<Bill> bills) =>
        money(bills.fold(0, (sum, bill) => sum + bill.amount), currency);
    final overdue = _with(BillStatus.overdue), soon = _with(BillStatus.dueSoon);
    if (overdue.isNotEmpty) return '${overdue.length} overdue, ${sum(overdue)}';
    if (soon.isNotEmpty) {
      return '${soon.length} due in the next 7 days, ${sum(soon)}';
    }
    final next = _with(BillStatus.later).firstOrNull;
    return next == null
        ? 'Nothing left to pay'
        : 'Next: ${next.name}, ${dayLabel(next.dueDate!)}';
  }

  List<Bill> _with(BillStatus status) => [
    for (final bill in state.bills ?? const <Bill>[])
      if (bill.status(today) == status) bill,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final overdue = _with(BillStatus.overdue).isNotEmpty;
    return Card(
      color: colors.billsFill,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(
          overdue ? AppIcons.warning : AppIcons.receiptFill,
          color: overdue ? Theme.of(context).colorScheme.error : colors.onBills,
        ),
        title: Text('Bills', style: TextStyle(color: colors.onBills)),
        subtitle: Text(
          withUpdated(
            context,
            _message,
            at: state.stale ? state.updatedAt : null,
            today: today,
          ),
          style: TextStyle(color: colors.onBills),
        ),
        trailing: Icon(AppIcons.caretRight, color: colors.onBills),
        onTap: onTap,
      ),
    );
  }
}
