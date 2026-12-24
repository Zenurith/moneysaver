import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/features/categories/model/category_shortlist.dart';

import '../../support/fake_category_repository.dart';

void main() {
  List<String> shown(int count, {String? selected}) {
    final list = shortlistCategories(
      [for (var i = 0; i < count; i++) testCategory('$i', 'Cat $i')],
      frequent: const ['6', 'deleted', '3'],
      selected: selected,
    );
    expect(list.ordered, hasLength(count));
    return [for (final c in list.ordered.take(list.shown)) c.id];
  }

  test('puts the most used first and keeps the rest in order', () {
    expect(shown(8), ['6', '3', '0', '1', '2']);
  });

  test('always shows the selected category', () {
    expect(shown(8, selected: '7'), ['6', '3', '0', '1', '2', '7']);
    expect(shown(8, selected: '3'), ['6', '3', '0', '1', '2']);
  });

  test('shows all when there are only a few', () {
    expect(shown(6), hasLength(6));
  });
}
