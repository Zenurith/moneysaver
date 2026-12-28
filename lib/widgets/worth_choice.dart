import 'package:material_ui/material_ui.dart';

import '../features/wishlist/model/wish.dart';
import 'choice_pill.dart';

/// The three answers to "Was it worth it?".
class WorthChoice extends StatelessWidget {
  final WishWorth? selected;
  final ValueChanged<WishWorth> onChanged;
  const WorthChoice({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final worth in WishWorth.values)
        ChoicePill(
          label: worth.label,
          selected: selected == worth,
          onTap: () => onChanged(worth),
        ),
    ],
  );
}
