import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/categories/presenter/category_presenter.dart';
import '../models/finance.dart';
import '../widgets/category_badge.dart';
import '../widgets/empty_state.dart';
import '../widgets/ruled_card.dart';
import 'category_editor.dart';

class CategoriesScreen extends StatelessWidget {
  final CategoryPresenter presenter;
  const CategoriesScreen({super.key, required this.presenter});

  void _edit(BuildContext context, [Category? category]) {
    presenter.clearError();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => CategoryEditor(presenter: presenter, category: category),
    );
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: state.fromCopy
          ? null
          : FloatingActionButton.extended(
              onPressed: state.loading ? null : () => _edit(context),
              icon: const Icon(AppIcons.plus),
              label: const Text('Add category'),
            ),
      body: SafeArea(child: _body(context, state)),
    ),
  );

  Widget _body(BuildContext context, CategoryState state) {
    if (state.categories.isEmpty) {
      if (state.loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.loadError == null) {
        return const EmptyState(
          icon: AppIcons.shapesFill,
          title: 'No categories yet',
          message: 'Add one to start organising your money.',
        );
      }
    }
    return RefreshIndicator(
      onRefresh: presenter.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Leaves room for the add button below the last row.
        padding: pagePadding(context, bottom: 96),
        children: [
          if (state.loadError case final error?)
            Row(
              children: [
                Expanded(child: Text(error)),
                TextButton(
                  onPressed: presenter.reload,
                  child: const Text('Try again'),
                ),
              ],
            ),
          for (final (type, title) in const [
            (EntryType.expense, 'Expenses'),
            (EntryType.income, 'Income'),
          ])
            if (state.ofType(type) case final list when list.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              RuledCard(
                children: [
                  for (final category in list)
                    ListTile(
                      leading: CategoryBadge(category),
                      title: Text(category.name),
                      trailing: state.fromCopy
                          ? null
                          : const Icon(AppIcons.caretRight),
                      onTap: state.fromCopy
                          ? null
                          : () => _edit(context, category),
                    ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}
