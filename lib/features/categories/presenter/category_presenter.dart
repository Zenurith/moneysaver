import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../model/category.dart';
import '../model/category_repository.dart';

class CategoryState {
  final List<Category> categories;
  final bool loading, saving;

  /// [loadError] is about the list; [error] is about the last save or delete.
  final String? loadError, error;
  CategoryState({
    List<Category> categories = const [],
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : categories = List.unmodifiable(categories);

  List<Category> ofType(EntryType type) => [
    for (final category in categories)
      if (category.type == type) category,
  ];
}

class CategoryPresenter extends Presenter<CategoryState> {
  final CategoryRepository _repository;
  String? _owner;
  int _generation = 0;
  CategoryPresenter(this._repository) : super(CategoryState());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    emit(CategoryState());
    if (owner != null) await reload();
  }

  Future<void> reload() async {
    if (_owner == null || state.loading || state.saving || disposed) return;
    final generation = _generation;
    final previous = state.categories;
    emit(CategoryState(categories: previous, loading: true));
    try {
      final loaded = await _repository.load();
      if (generation == _generation) {
        emit(CategoryState(categories: _sorted(loaded)));
      }
    } catch (error) {
      if (generation == _generation) {
        emit(CategoryState(categories: previous, loadError: error.toString()));
      }
    }
  }

  /// Adds a category, or changes the one with [id].
  Future<bool> save(CategoryDraft draft, {String? id}) async {
    final name = draft.name.trim();
    final duplicate = state.categories.any(
      (c) =>
          c.id != id &&
          c.type == draft.type &&
          c.name.trim().toLowerCase() == name.toLowerCase(),
    );
    final invalid =
        CategoryInputRules.name(name) ??
        (duplicate ? 'You already have a category with this name.' : null);
    final clean = CategoryDraft(
      name: name,
      type: draft.type,
      icon: draft.icon,
      color: draft.color,
    );
    return _change(invalid, () async {
      final saved = id == null
          ? await _repository.add(clean)
          : await _repository.update(id, clean);
      return (List<Category> current) => [
        for (final category in current)
          if (category.id != saved.id) category,
        saved,
      ];
    });
  }

  Future<bool> delete(String id) => _change(null, () async {
    await _repository.delete(id);
    return (List<Category> current) => [
      for (final category in current)
        if (category.id != id) category,
    ];
  });

  void clearError() {
    if (state.error != null && !state.saving) {
      emit(CategoryState(categories: state.categories));
    }
  }

  Future<bool> _change(
    String? invalid,
    Future<List<Category> Function(List<Category>)> Function() action,
  ) async {
    if (_owner == null || state.loading || state.saving || disposed) {
      return false;
    }
    final generation = _generation;
    final previous = state.categories;
    if (invalid != null) {
      emit(CategoryState(categories: previous, error: invalid));
      return false;
    }
    emit(CategoryState(categories: previous, saving: true));
    try {
      final apply = await action();
      if (generation != _generation || disposed) return false;
      emit(CategoryState(categories: _sorted(apply(previous))));
      effect(const DataChanged());
      return true;
    } catch (error) {
      if (generation == _generation) {
        emit(CategoryState(categories: previous, error: error.toString()));
      }
      return false;
    }
  }

  static List<Category> _sorted(List<Category> categories) =>
      [...categories]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
