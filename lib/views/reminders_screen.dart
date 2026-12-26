import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/reminders/presenter/reminder_presenter.dart';
import '../widgets/ruled_card.dart';

/// "9:00 AM", or as the device writes times.
String reminderTime(BuildContext context, int minuteOfDay) => TimeOfDay(
  hour: minuteOfDay ~/ 60,
  minute: minuteOfDay % 60,
).format(context);

/// Turns reminders on or off and sets their time.
class RemindersScreen extends StatelessWidget {
  final ReminderPresenter presenter;
  const RemindersScreen({super.key, required this.presenter});

  Future<void> _pickTime(BuildContext context, int current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null) {
      await presenter.setTime(picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenter,
    builder: (context, state) {
      final settings = state.settings;
      final message =
          state.error ??
          (state.blocked
              ? 'Your phone is blocking these reminders. Allow notifications '
                    'for Money Saver in your phone settings.'
              : null);
      return Scaffold(
        appBar: AppBar(title: const Text('Reminders')),
        body: SafeArea(
          child: settings == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: pagePadding(context),
                  children: [
                    RuledCard(
                      children: [
                        SwitchListTile(
                          title: const Text('Bills and wishlist'),
                          subtitle: const Text(
                            'The day before a bill is due, on the day, and every '
                            'day while it is overdue. Also when a wishlist wait '
                            'is over.',
                          ),
                          value: settings.enabled,
                          onChanged: state.busy ? null : presenter.setEnabled,
                        ),
                        ListTile(
                          enabled: settings.enabled && !state.busy,
                          title: const Text('Time'),
                          trailing: Text(
                            reminderTime(context, settings.minuteOfDay),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          onTap: () => _pickTime(context, settings.minuteOfDay),
                        ),
                        SwitchListTile(
                          title: const Text('Budgets'),
                          subtitle: const Text(
                            'When you reach the warning level of a budget, and '
                            'when you go over it.',
                          ),
                          value: settings.budgets,
                          onChanged: state.busy ? null : presenter.setBudgets,
                        ),
                      ],
                    ),
                    if (message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            message,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Notifications show names but not amounts, because they '
                      'can appear on your lock screen. Your phone may deliver '
                      'bill and wishlist reminders up to an hour late to save '
                      'battery. Budgets are checked when you save spending or '
                      'open the app. These settings are for this device only.',
                      style: TextStyle(color: context.colors.mutedInk),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}
