import 'category.dart';

/// Puts the [frequent] categories first and says how many to show before
/// asking for the rest. [selected] is always among those shown.
({List<Category> ordered, int shown}) shortlistCategories(
  List<Category> categories, {
  required List<String> frequent,
  String? selected,
  int limit = 5,
}) {
  final byId = {for (final category in categories) category.id: category};
  final ordered = [for (final id in frequent) ?byId.remove(id), ...byId.values];
  // A button that reveals a single category is no quicker than the category.
  if (ordered.length <= limit + 1) {
    return (ordered: ordered, shown: ordered.length);
  }
  final position = ordered.indexWhere((c) => c.id == selected);
  if (position < limit) return (ordered: ordered, shown: limit);
  ordered.insert(limit, ordered.removeAt(position));
  return (ordered: ordered, shown: limit + 1);
}
