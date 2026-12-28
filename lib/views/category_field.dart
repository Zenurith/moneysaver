import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../models/finance.dart';
import '../widgets/category_choice.dart';

/// Asks for a category of [type], the most used ones first.
class CategoryField extends StatelessWidget {
  final AppPresenters presenters;
  final EntryType type;
  final String? selected;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String> validator;
  const CategoryField({
    super.key,
    required this.presenters,
    required this.type,
    required this.selected,
    required this.onChanged,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.categories,
    builder: (context, state) {
      final categories = state.ofType(type);
      if (categories.isEmpty) {
        if (state.loading) return const LinearProgressIndicator();
        return Row(
          children: [
            Expanded(
              child: Text(
                state.loadError ?? 'Add a category in Settings first.',
              ),
            ),
            if (state.loadError != null)
              TextButton(
                onPressed: presenters.categories.reload,
                child: const Text('Try again'),
              ),
          ],
        );
      }
      final ids = [for (final category in categories) category.id];
      return CategoryChoice(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('category ${ids.join()}'),
        categories: categories,
        frequent: presenters.recentChoices.state.categoryIds,
        initialValue: ids.contains(selected) ? selected : null,
        onChanged: onChanged,
        validator: validator,
      );
    },
  );
}
