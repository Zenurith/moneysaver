import 'package:material_ui/material_ui.dart';

import '../core/view/category_style.dart';
import '../features/categories/model/category.dart';
import '../features/categories/model/category_shortlist.dart';
import 'choice_pill.dart';

/// The most used categories as buttons, with the rest behind "More".
class CategoryChoice extends StatefulWidget {
  final List<Category> categories;

  /// Ids, the most used first.
  final List<String> frequent;
  final String? initialValue;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String> validator;
  const CategoryChoice({
    super.key,
    required this.categories,
    required this.frequent,
    required this.initialValue,
    required this.onChanged,
    required this.validator,
  });

  @override
  State<CategoryChoice> createState() => _CategoryChoiceState();
}

class _CategoryChoiceState extends State<CategoryChoice> {
  /// Worked out once, so buttons never move under a finger.
  late final _list = shortlistCategories(
    widget.categories,
    frequent: widget.frequent,
    selected: widget.initialValue,
  );
  bool _all = false;

  @override
  Widget build(BuildContext context) => FormField<String>(
    initialValue: widget.initialValue,
    validator: widget.validator,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Category'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final category
                in _all ? _list.ordered : _list.ordered.take(_list.shown))
              ChoicePill(
                label: category.name,
                icon: categoryIcon(category.icon),
                iconColor: categoryColor(context, category.color),
                selected: field.value == category.id,
                onTap: () {
                  field.didChange(category.id);
                  widget.onChanged(category.id);
                },
              ),
            if (!_all && _list.shown < _list.ordered.length)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: const Text('More'),
              ),
          ],
        ),
        if (field.errorText case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
      ],
    ),
  );
}
