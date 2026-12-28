import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../models/finance.dart';
import 'choice_pill.dart';

/// Today and yesterday in one tap, and a calendar for any other day.
class DateChoice extends StatelessWidget {
  final DateTime date, today;
  final ValueChanged<DateTime> onChanged;

  /// Opens the calendar.
  final VoidCallback onPickOther;
  const DateChoice({
    super.key,
    required this.date,
    required this.today,
    required this.onChanged,
    required this.onPickOther,
  });

  @override
  Widget build(BuildContext context) {
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final other = date != today && date != yesterday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Date'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoicePill(
              label: 'Today',
              selected: date == today,
              onTap: () => onChanged(today),
            ),
            ChoicePill(
              label: 'Yesterday',
              selected: date == yesterday,
              onTap: () => onChanged(yesterday),
            ),
            ChoicePill(
              label: other ? dayLabel(date) : 'Other day',
              icon: AppIcons.calendarBlank,
              selected: other,
              onTap: onPickOther,
            ),
          ],
        ),
      ],
    );
  }
}
