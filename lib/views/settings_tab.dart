import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/appearance/model/appearance_repository.dart';
import '../widgets/ruled_card.dart';
import 'categories_screen.dart';
import 'csv_import_screen.dart';
import 'delete_account_screen.dart';
import 'deleted_transactions_screen.dart';
import 'export_screen.dart';
import 'reminders_screen.dart';

class SettingsTab extends StatelessWidget {
  final AppPresenters presenters;
  const SettingsTab({super.key, required this.presenters});

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.auth,
    builder: (context, state) {
      final account = state.account;
      if (account == null) return const SizedBox.shrink();
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          RuledCard(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: Text(account.name),
                subtitle: Text(account.email),
              ),
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Currency'),
                subtitle: Text(account.currency),
              ),
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('Categories'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        CategoriesScreen(presenter: presenters.categories),
                  ),
                ),
              ),
              _appearance(),
              if (presenters.reminders.supported) _reminders(),
              ListTile(
                leading: const Icon(Icons.file_open_outlined),
                title: const Text('Import transactions'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  presenters.csvImport.open();
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CsvImportScreen(
                        presenter: presenters.csvImport,
                        currency: account.currency,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.ios_share_rounded),
                title: const Text('Export transactions'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  presenters.export.setMonth(null);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ExportScreen(
                        presenter: presenters.export,
                        currency: account.currency,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.restore_from_trash_outlined),
                title: const Text('Recently deleted'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  presenters.deletedTransactions.reload();
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => DeletedTransactionsScreen(
                        presenter: presenters.deletedTransactions,
                        currency: account.currency,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          if (state.error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: state.busy ? null : presenters.auth.signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: state.busy
                ? null
                : () {
                    presenters.auth.clearMessages();
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            DeleteAccountScreen(presenter: presenters.auth),
                      ),
                    );
                  },
            child: const Text('Delete account'),
          ),
        ],
      );
    },
  );

  Widget _appearance() => PresenterBuilder(
    presenter: presenters.appearance,
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ListTile(
          leading: Icon(Icons.contrast_rounded),
          title: Text('Appearance'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SegmentedButton<Appearance>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Appearance.system, label: Text('System')),
              ButtonSegment(value: Appearance.light, label: Text('Light')),
              ButtonSegment(value: Appearance.dark, label: Text('Dark')),
            ],
            selected: {state.appearance},
            onSelectionChanged: (value) =>
                presenters.appearance.choose(value.single),
          ),
        ),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );

  Widget _reminders() => PresenterBuilder(
    presenter: presenters.reminders,
    builder: (context, state) => ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: const Text('Reminders'),
      subtitle: Text(switch (state.settings) {
        null => 'Loading…',
        final settings when !settings.anyOn => 'Off',
        _ when state.blocked => 'Blocked by your phone',
        final settings when !settings.anyTimed => 'On for budgets',
        final settings => 'On, ${reminderTime(context, settings.minuteOfDay)}',
      }),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () {
        presenters.reminders.checkPermission();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RemindersScreen(presenter: presenters.reminders),
          ),
        );
      },
    ),
  );
}
