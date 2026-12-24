import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/category_style.dart';
import '../features/budgets/model/budget.dart';
import '../features/categories/model/category.dart';
import '../models/finance.dart';

class BudgetCard extends StatelessWidget {
  final BudgetProgress progress;
  final Category? category;
  final String currency;
  final VoidCallback onTap;
  const BudgetCard({
    super.key,
    required this.progress,
    required this.category,
    required this.currency,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final overall = progress.budget.categoryId == null;
    final limit = progress.budget.limit;
    final amount = money(progress.left.abs(), currency);
    // Colour always comes with an icon and words.
    final (color, icon, message) = switch (progress.status) {
      BudgetStatus.onTrack => (
        green,
        Icons.check_circle_outline_rounded,
        '$amount left',
      ),
      BudgetStatus.nearLimit => (
        warning,
        Icons.warning_amber_rounded,
        progress.left == 0 ? 'Limit reached' : 'Close to limit: $amount left',
      ),
      BudgetStatus.over => (
        Theme.of(context).colorScheme.error,
        Icons.error_outline_rounded,
        'Over by $amount',
      ),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    overall
                        ? Icons.account_balance_wallet_rounded
                        : categoryIcon(category?.icon ?? ''),
                    size: 20,
                    color: overall
                        ? green
                        : categoryColor(category?.color ?? ''),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      overall ? 'All spending' : category?.name ?? 'Category',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${money(progress.spent, currency)} of '
                '${money(limit, currency)}',
                style: const TextStyle(color: mutedInk),
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: (progress.spent / limit).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: color,
                  backgroundColor: outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Expanded(child: Text(message)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
