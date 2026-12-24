import 'category.dart';

abstract interface class CategoryRepository {
  Future<List<Category>> load();
  Future<Category> add(CategoryDraft draft);

  /// Changes the name, icon and colour. The type is fixed once created.
  Future<Category> update(String id, CategoryDraft draft);

  /// Fails when transactions still use the category.
  Future<void> delete(String id);
}
