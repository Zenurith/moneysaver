import 'package:material_ui/material_ui.dart';

import '../core/view/category_style.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/categories/presenter/category_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.loading ? null : () => _edit(context),
        icon: const Icon(Icons.add_rounded),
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
          icon: Icons.category_outlined,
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
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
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
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final category in list)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: categoryColor(category.color),
                          foregroundColor: Colors.white,
                          child: Icon(categoryIcon(category.icon), size: 20),
                        ),
                        title: Text(category.name),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _edit(context, category),
                      ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}
