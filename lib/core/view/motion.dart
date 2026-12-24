import 'package:material_ui/material_ui.dart';

/// How long an animation takes: no time at all when the phone is set to reduce
/// motion. Keep everyday animations under 300 milliseconds.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);
