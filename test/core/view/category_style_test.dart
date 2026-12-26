import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/view/app_theme.dart';
import 'package:pratical/core/view/category_style.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('category icons can be seen on their badge in '
        '${brightness.name} mode', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(brightness),
          home: Builder(
            builder: (current) {
              context = current;
              return const SizedBox();
            },
          ),
        ),
      );
      for (final MapEntry(key: hex, value: name) in categoryColors.entries) {
        final color = categoryColor(context, hex);
        // The same tint as CategoryBadge, on a card.
        final badge = Color.alphaBlend(
          color.withValues(alpha: .12),
          context.colors.cardFill,
        );
        expect(_contrast(color, badge), greaterThanOrEqualTo(3), reason: name);
      }
    });
  }
}
