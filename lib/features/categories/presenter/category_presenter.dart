import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../model/category.dart';
import '../model/category_repository.dart';

class CategoryState {
  final List<Category> categories;

  /// Whether [categories] are the copy kept on this device, which can be old.
  final bool fromCopy;
  final bool loading, saving;

  /// [loadError] is about the list; [error] is about the last save or delete.
  final String? loadError, error;
  CategoryState({
    List<Category> categories = const [],
    this.fromCopy = false,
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
  final SavedCopy<List<Category>>? _copy;
  String? _owner;
  int _generation = 0;
  bool _loaded = false;
  CategoryPresenter(this._repository, {this._copy}) : super(CategoryState());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _loaded = false;
    emit(CategoryState());
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Until they are loaded, or instead when there is no connection.
  Future<void> _showCopy(String owner) async {
    final categories = await _copy?.read(owner);
    if (categories == null || _loaded || owner != _owner) return;
    emit(
      CategoryState(
        categories: categories,
        fromCopy: true,
        loading: state.loading,
        loadError: state.loadError,
      ),
    );
  }

  Future<void> reload() async {
    if (_owner == null || state.loading || state.saving || disposed) return;
    final generation = _generation;
    emit(
      CategoryState(
        categories: state.categories,
        fromCopy: state.fromCopy,
        loading: true,
      ),
    );
    try {
      final loaded = await _repository.load();
      if (generation == _generation) {
        _show(_sorted(loaded));
      }
    } catch (error) {
      if (generation == _generation) {
        emit(
          CategoryState(
            categories: state.categories,
            fromCopy: state.fromCopy,
            loadError: error.toString(),
          ),
        );
      }
    }
  }

  void _show(List<Category> categories) {
    _loaded = true;
    emit(CategoryState(categories: categories));
    unawaited(_copy?.write(_owner!, categories));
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
      emit(
        CategoryState(
          categories: state.categories,
          fromCopy: state.fromCopy,
          loadError: state.loadError,
        ),
      );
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
    final refused = state.fromCopy ? viewOnlyMessage : invalid;
    if (refused != null) {
      emit(
        CategoryState(
          categories: previous,
          fromCopy: state.fromCopy,
          loadError: state.loadError,
          error: refused,
        ),
      );
      return false;
    }
    emit(CategoryState(categories: previous, saving: true));
    try {
      final apply = await action();
      if (generation != _generation || disposed) return false;
      _show(_sorted(apply(previous)));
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
