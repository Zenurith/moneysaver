import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/category_style.dart';
import '../core/view/presenter_builder.dart';
import '../features/categories/model/category.dart';
import '../features/categories/presenter/category_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';

/// Bottom sheet for adding a category, or editing and deleting [category].
class CategoryEditor extends StatefulWidget {
  final CategoryPresenter presenter;
  final Category? category;
  const CategoryEditor({super.key, required this.presenter, this.category});

  @override
  State<CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<CategoryEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name);
  late var _type = widget.category?.type ?? EntryType.expense;
  late var _icon = widget.category?.icon ?? categoryIcons.keys.first;
  late var _color = widget.category?.color ?? categoryColors.keys.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenter.save(
      CategoryDraft(name: _name.text, type: _type, icon: _icon, color: _color),
      id: widget.category?.id,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  Future<void> _delete(Category category) async {
    final confirmed = await confirmDelete(
      context,
      'Delete "${category.name}"?',
      message: category.type == EntryType.expense
          ? 'Its budgets in every month are deleted too. This cannot be undone.'
          : 'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    final deleted = await widget.presenter.delete(category.id);
    if (deleted && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenter,
    builder: (context, state) {
      final category = widget.category;
      final error = Theme.of(context).colorScheme.error;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                category == null ? 'New category' : 'Edit category',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              if (category == null) ...[
                SegmentedButton<EntryType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: EntryType.expense,
                      label: Text('Expense'),
                    ),
                    ButtonSegment(
                      value: EntryType.income,
                      label: Text('Income'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (value) =>
                      setState(() => _type = value.single),
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: CategoryInputRules.name,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 20),
              const Text('Icon'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final MapEntry(key: name, value: style)
                      in categoryIcons.entries)
                    IconButton(
                      tooltip: style.label,
                      isSelected: _icon == name,
                      style: IconButton.styleFrom(
                        backgroundColor: _icon == name ? lime : null,
                        foregroundColor: _icon == name ? onLime : null,
                      ),
                      onPressed: () => setState(() => _icon = name),
                      icon: Icon(style.icon),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Text('Colour'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final MapEntry(key: hex, value: label)
                      in categoryColors.entries)
                    IconButton(
                      tooltip: label,
                      isSelected: _color == hex,
                      onPressed: () => setState(() => _color = hex),
                      icon: CircleAvatar(
                        radius: 16,
                        backgroundColor: categoryColor(context, hex),
                        child: _color == hex
                            ? Icon(
                                AppIcons.check,
                                size: 18,
                                color: context.colors.canvas,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              if (state.error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(message, style: TextStyle(color: error)),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: state.saving || state.loading ? null : _save,
                child: Text(state.saving ? 'One moment…' : 'Save'),
              ),
              if (category != null)
                TextButton(
                  onPressed: state.saving || state.loading
                      ? null
                      : () => _delete(category),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete category'),
                ),
            ],
          ),
        ),
      );
    },
  );
}
