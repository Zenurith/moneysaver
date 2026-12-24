import '../../../models/finance.dart';

class Category {
  final String id, name, icon, color;
  final EntryType type;
  const Category({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
  });
}

class CategoryDraft {
  final String name, icon, color;
  final EntryType type;
  const CategoryDraft({
    required this.name,
    required this.type,
    this.icon = 'category',
    this.color = '#4D8B70',
  });
}

abstract final class CategoryInputRules {
  static String? name(String? value) {
    final length = (value ?? '').trim().runes.length;
    if (length == 0) return 'Enter a category name';
    return length > 40 ? 'Use at most 40 characters' : null;
  }
}
