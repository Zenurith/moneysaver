import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../models/finance.dart';

/// Month name with arrows to the previous and next month.
class MonthPicker extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChanged;
  const MonthPicker({super.key, required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            monthLabel(month),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Previous month',
        onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
        icon: const Icon(AppIcons.caretLeft),
      ),
      IconButton(
        tooltip: 'Next month',
        onPressed: () => onChanged(DateTime(month.year, month.month + 1)),
        icon: const Icon(AppIcons.caretRight),
      ),
    ],
  );
}
