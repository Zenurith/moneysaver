import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/categories/model/category.dart';
import '../features/categories/model/category_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseCategoryRepository implements CategoryRepository {
  static const _columns = 'id, name, type, icon, color';
  static const _messages = {
    '23505': 'You already have a category with this name.',
    '23503':
        'This category is used by transactions or bills, '
        'so it cannot be deleted.',
    'PGRST116': 'This category no longer exists.',
  };
  final SupabaseClient _client;
  const SupabaseCategoryRepository(this._client);

  SupabaseQueryBuilder get _table => _client.from('categories');

  @override
  Future<List<Category>> load() => guardSupabase(
    () async => (await _table.select(_columns)).map(_category).toList(),
  );

  @override
  Future<Category> add(CategoryDraft draft) => guardSupabase(
    () async => _category(
      await _table
          .insert({..._values(draft), 'type': draft.type.name})
          .select(_columns)
          .single(),
    ),
    messages: _messages,
  );

  @override
  Future<Category> update(String id, CategoryDraft draft) => guardSupabase(
    () async => _category(
      await _table
          .update(_values(draft))
          .eq('id', id)
          .select(_columns)
          .single(),
    ),
    messages: _messages,
  );

  @override
  Future<void> delete(String id) => guardSupabase(
    () async => await _table.delete().eq('id', id),
    messages: _messages,
  );

  static Map<String, String> _values(CategoryDraft draft) => {
    'name': draft.name,
    'icon': draft.icon,
    'color': draft.color,
  };

  static Category _category(Map<String, dynamic> row) => Category(
    id: row['id'] as String,
    name: row['name'] as String,
    type: EntryType.values.byName(row['type'] as String),
    icon: row['icon'] as String,
    color: row['color'] as String,
  );
}
