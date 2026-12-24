import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../models/finance.dart';

/// "RM 40.00 of RM 100.00", with the first amount standing out.
class AmountOf extends StatelessWidget {
  final int amount, total;
  final String currency;
  const AmountOf(this.amount, this.total, this.currency, {super.key});

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: money(amount, currency),
          style: TextStyle(
            color: context.colors.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextSpan(text: ' of ${money(total, currency)}'),
      ],
    ),
    style: TextStyle(color: context.colors.mutedInk),
  );
}
