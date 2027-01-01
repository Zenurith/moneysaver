import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/category_style.dart';
import '../features/budgets/model/budget.dart';
import '../features/categories/model/category.dart';
import '../models/finance.dart';
import 'amount_of.dart';

class BudgetCard extends StatelessWidget {
  final BudgetProgress progress;
  final Category? category;
  final String currency;

  /// Null when it cannot be changed now.
  final VoidCallback? onTap;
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
        context.colors.positive,
        AppIcons.checkCircle,
        '$amount left',
      ),
      BudgetStatus.nearLimit => (
        context.colors.warning,
        AppIcons.warning,
        progress.left == 0 ? 'Limit reached' : 'Close to limit: $amount left',
      ),
      BudgetStatus.over => (
        Theme.of(context).colorScheme.error,
        AppIcons.warningCircle,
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
                        ? AppIcons.walletFill
                        : categoryIcon(category?.icon ?? ''),
                    size: 20,
                    color: overall
                        ? context.colors.ink
                        : categoryColor(context, category?.color ?? ''),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      overall ? 'All spending' : category?.name ?? 'Category',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AmountOf(progress.spent, limit, currency),
              const SizedBox(height: 12),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: (progress.spent / limit).clamp(0, 1).toDouble(),
                  minHeight: 4,
                  color: color,
                  backgroundColor: context.colors.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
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
      ),
    );
  }
}
