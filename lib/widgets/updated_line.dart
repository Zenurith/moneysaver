import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../models/finance.dart';
import 'status_line.dart';

/// For example "Updated yesterday, 2:20 PM".
String updatedLabel(BuildContext context, DateTime at, DateTime today) {
  final time = TimeOfDay.fromDateTime(at).format(context);
  final day = dateOf(at);
  if (day == dateOf(today)) return 'Updated today, $time';
  if (day == dateOf(DateTime(today.year, today.month, today.day - 1))) {
    return 'Updated yesterday, $time';
  }
  return 'Updated ${dayLabel(at)}, $time';
}

/// [message] for a card, with a line below for [at] when that is not null.
String withUpdated(
  BuildContext context,
  String message, {
  required DateTime? at,
  required DateTime today,
}) => at == null ? message : '$message\n${updatedLabel(context, at, today)}';

/// Says when the figures below were loaded, for when newer ones did not load.
class UpdatedLine extends StatelessWidget {
  final DateTime at, today;
  const UpdatedLine({super.key, required this.at, required this.today});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: StatusLine(
      icon: AppIcons.clock,
      color: context.colors.mutedInk,
      text: updatedLabel(context, at, today),
    ),
  );
}
