import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';

/// Colour panel that opens a section of the app and sums it up.
class FeatureTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title, message;
  final VoidCallback onTap;
  const FeatureTile({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(tileRadius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 24, color: onTile),
            const SizedBox(height: 24),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 28, height: 1.1, color: onTile),
            ),
            const SizedBox(height: 4),
            Text(message, style: const TextStyle(fontSize: 13, color: onTile)),
          ],
        ),
      ),
    ),
  );
}
