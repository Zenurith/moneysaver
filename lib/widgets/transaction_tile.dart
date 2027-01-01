import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../features/categories/model/category.dart';
import '../features/transactions/model/transaction.dart';
import '../models/finance.dart';
import 'category_badge.dart';

class TransactionTile extends StatelessWidget {
  final Transaction transaction;
  final Category? category;
  final String currency;
  final bool showDate;

  /// Null when it cannot be changed now.
  final VoidCallback? onTap;
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.category,
    required this.currency,
    required this.onTap,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final income = transaction.type == EntryType.income;
    final details = [
      if (showDate) dayLabel(transaction.date),
      if (transaction.note.isNotEmpty) transaction.note,
    ].join(' · ');
    return ListTile(
      leading: CategoryBadge(category),
      title: Text(
        category?.name ?? 'Category',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: details.isEmpty
          ? null
          : Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${income ? '+' : '-'}${money(transaction.amount, currency)}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: income ? context.colors.positive : context.colors.ink,
            ),
          ),
        ),
      ),
      onTap: onTap,
    );
  }
}
