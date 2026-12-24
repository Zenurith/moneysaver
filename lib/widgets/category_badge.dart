import 'package:material_ui/material_ui.dart';

import '../core/view/category_style.dart';
import '../features/categories/model/category.dart';

/// Icon of a category on a light tint of its colour.
class CategoryBadge extends StatelessWidget {
  final Category? category;
  const CategoryBadge(this.category, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = categoryIconColor(category?.color ?? '');
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(categoryIcon(category?.icon ?? ''), size: 20, color: color),
    );
  }
}
