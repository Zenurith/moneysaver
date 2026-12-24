import 'package:material_ui/material_ui.dart';

/// Card of rows with a line between them, like a page in a passbook.
class RuledCard extends StatelessWidget {
  final List<Widget> children;
  const RuledCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          child,
        ],
      ],
    ),
  );
}
