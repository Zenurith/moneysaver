import 'dart:async';

import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/categories/model/category_repository.dart';
import 'package:pratical/models/finance.dart';

Category testCategory(
  String id,
  String name, {
  EntryType type = EntryType.expense,
}) => Category(
  id: id,
  name: name,
  type: type,
  icon: 'category',
  color: '#4D8B70',
);

class FakeCategoryRepository implements CategoryRepository {
  List<Category> stored = [
    testCategory('food', 'Food'),
    testCategory('bills', 'bills'),
    testCategory('salary', 'Salary', type: EntryType.income),
  ];
  final calls = <String>[];
  Object? error;
  Completer<void>? gate;

  Future<T> _run<T>(String call, T Function() result) async {
    calls.add(call);
    await gate?.future;
    if (error != null) throw error!;
    return result();
  }

  Category _from(String id, CategoryDraft draft) => Category(
    id: id,
    name: draft.name,
    type: draft.type,
    icon: draft.icon,
    color: draft.color,
  );

  @override
  Future<List<Category>> load() {
    final result = stored;
    return _run('load', () => result);
  }

  @override
  Future<Category> add(CategoryDraft draft) =>
      _run('add ${draft.name}', () => _from('new', draft));
  @override
  Future<Category> update(String id, CategoryDraft draft) =>
      _run('update $id ${draft.name}', () => _from(id, draft));
  @override
  Future<void> delete(String id) => _run('delete $id', () {});
}
