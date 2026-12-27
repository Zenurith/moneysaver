import 'package:material_ui/material_ui.dart';

/// A small coloured icon with the status in words.
class StatusLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const StatusLine({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 20, color: color),
      ),
      const SizedBox(width: 8),
      Expanded(child: Text(text)),
    ],
  );
}
