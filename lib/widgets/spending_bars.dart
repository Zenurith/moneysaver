import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/category_style.dart';
import '../features/categories/model/category.dart';
import '../models/category_total.dart';
import '../models/finance.dart';

/// Spending per category, largest first. Only the largest bar is in the
/// dark ink, because length carries the meaning; every amount is also written out.
class SpendingBars extends StatefulWidget {
  final List<CategoryTotal> totals;
  final Map<String, Category> categories;
  final String currency;
  const SpendingBars({
    super.key,
    required this.totals,
    required this.categories,
    required this.currency,
  });

  @override
  State<SpendingBars> createState() => _SpendingBarsState();
}

class _SpendingBarsState extends State<SpendingBars> {
  static const _short = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final totals = widget.totals;
    final sum = totals.fold(0, (sum, total) => sum + total.amount);
    final largest = totals.fold(0, (top, total) => max(top, total.amount));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final total in _all ? totals : totals.take(_short))
          _bar(total, sum, largest),
        if (totals.length > _short)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show less' : 'Show all ${totals.length}'),
          ),
      ],
    );
  }

  Widget _bar(CategoryTotal total, int sum, int largest) {
    final category = widget.categories[total.categoryId];
    final percent = total.amount * 100 / sum;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  categoryIcon(category?.icon ?? ''),
                  size: 18,
                  color: categoryColor(context, category?.color ?? ''),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    category?.name ?? 'Category',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                // Shrinks very large amounts to fit small phones.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      money(total.amount, widget.currency),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    percent < 1 ? '<1%' : '${percent.round()}%',
                    textAlign: TextAlign.end,
                    style: TextStyle(color: context.colors.mutedInk),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: total.amount / largest,
                child: Container(
                  height: 4,
                  constraints: const BoxConstraints(minWidth: 2),
                  decoration: BoxDecoration(
                    color: total.amount == largest
                        ? context.colors.ink
                        : context.colors.quietBar,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
