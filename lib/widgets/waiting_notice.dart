import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/transactions/model/waiting_transaction.dart';
import '../models/finance.dart';
import 'status_line.dart';

/// Says that the totals below leave out what is still to send. Takes no room
/// when nothing is.
class WaitingNotice extends StatelessWidget {
  final AppPresenters presenters;
  const WaitingNotice({super.key, required this.presenters});

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.waiting,
    builder: (context, state) => state.items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: StatusLine(
              icon: AppIcons.clock,
              color: context.colors.warning,
              text: _text(state.items),
            ),
          ),
  );

  String _text(List<WaitingTransaction> items) {
    final currency = presenters.auth.state.account?.currency ?? '';
    // Keeps "RM" on the same line as its number.
    String amount(int value) =>
        money(value, currency).replaceAll(' ', '\u00a0');
    final (:spent, :received) = WaitingTransaction.totals(items);
    final amounts = [
      if (spent > 0) '${amount(spent)} spent',
      if (received > 0) '${amount(received)} received',
    ].join(', ');
    return '${waitingCount(items.length)} not counted: $amounts';
  }
}

/// For example "2 waiting transactions".
String waitingCount(int count) =>
    '$count waiting ${count == 1 ? 'transaction' : 'transactions'}';
