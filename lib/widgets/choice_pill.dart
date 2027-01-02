import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';

/// One of a few choices that are all in view, picked with a single tap.
class ChoicePill extends StatelessWidget {
  final String label;
  final IconData? icon;

  /// Colour of the icon while not selected.
  final Color? iconColor;
  final bool selected;

  /// Null for an option that is shown but cannot be picked.
  final VoidCallback? onTap;
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = this.icon;
    final onTap = this.onTap;
    return ChoiceChip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 18,
              color: selected ? onLime : iconColor ?? colors.ink,
            ),
      selected: selected,
      onSelected: onTap == null ? null : (_) => onTap(),
      showCheckmark: false,
      labelStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: selected ? onLime : colors.ink),
      backgroundColor: colors.surface,
      selectedColor: lime,
      shape: const StadiumBorder(),
      // Also marks the choice for people who cannot tell lime from white.
      side: BorderSide(
        color: selected ? colors.ink : colors.controlOutline,
        width: selected ? 2 : 1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    );
  }
}
