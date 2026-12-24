import 'dart:math';

import 'package:flutter/widgets.dart';

/// Padding for a screen that fills the window. Keeps its content readable, and
/// centred, on wide windows.
EdgeInsets pagePadding(
  BuildContext context, {
  double top = 8,
  double bottom = 24,
}) {
  const maxWidth = 720.0;
  final side = max(24.0, (MediaQuery.sizeOf(context).width - maxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}
