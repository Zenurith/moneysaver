import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/wishlist/model/month_money.dart';
import '../features/wishlist/presenter/month_money_presenter.dart';
import '../models/finance.dart';

/// What paying [price] now would mean for this month.
class WishImpactCard extends StatelessWidget {
  final MonthMoneyState state;
  final int price;
  final String currency;
  final VoidCallback onRetry;
  const WishImpactCard({
    super.key,
    required this.state,
    required this.price,
    required this.currency,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final money = state.money;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: money != null
            ? _facts(context, money)
            : state.error == null
            ? const LinearProgressIndicator()
            : Row(
                children: [
                  const Expanded(
                    child: Text('Could not compare this with your month.'),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _facts(BuildContext context, MonthMoney month) {
    final colors = context.colors;
    String text(int amount) => money(amount, currency);
    // Colour always comes with an icon and words.
    final (color, icon, title) = switch (month.verdict(price)) {
      WishVerdict.fits => (
        colors.positive,
        Icons.check_circle_outline_rounded,
        'Fits this month',
      ),
      WishVerdict.wait => (
        colors.warning,
        Icons.schedule_rounded,
        'Better to wait',
      ),
      WishVerdict.unknown => (
        colors.mutedInk,
        Icons.info_outline_rounded,
        'Not enough to go on',
      ),
    };
    final over = month.overBudget(null, price);
    final share = month.share(price);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          month.income == 0
              ? 'No income is recorded this month yet, so there is nothing to '
                    'compare the price with.'
              : month.left <= 0
              ? 'You have nothing left this month.'
              : share == null
              ? 'This is ${text(price - month.left)} more than the '
                    '${text(month.left)} you have left this month.'
              : 'This is $share% of the ${text(month.left)} you have left this '
                    'month.',
        ),
        if (over > 0) ...[
          const SizedBox(height: 8),
          Text(
            'It would put you ${text(over)} over your budget for all spending.',
          ),
        ],
        if (month.income > 0 && month.billsDue > 0) ...[
          const SizedBox(height: 8),
          Text(
            'Bills of ${text(month.billsDue)} still due this month are already '
            'taken off.',
            style: TextStyle(color: colors.mutedInk),
          ),
        ],
      ],
    );
  }
}
