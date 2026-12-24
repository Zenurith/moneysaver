import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';

/// Small technical label in capitals. Read out as normal text.
class MonoLabel extends StatelessWidget {
  final String text;
  final Color color;
  const MonoLabel(this.text, {super.key, this.color = textMuted});

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    semanticsLabel: text,
    style: dataText.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      letterSpacing: .25,
      color: color,
    ),
  );
}
