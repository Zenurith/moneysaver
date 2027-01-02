import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/presenter_builder.dart';
import '../features/appearance/model/appearance_repository.dart';
import '../widgets/confirm_delete.dart';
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

  Future<void> _signOut(BuildContext context) async {
    final waiting = presenters.waiting.state.items.length;
    if (waiting > 0 &&
        !await confirmDelete(
          context,
          'Sign out?',
          message: waiting == 1
              ? '1 transaction has not been sent and will be lost.'
              : '$waiting transactions have not been sent and will be lost.',
          action: 'Sign out anyway',
        )) {
      return;
    }
    await presenters.auth.signOut();
  }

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
                leading: const Icon(AppIcons.userCircleFill),
                title: Text(account.name),
                subtitle: Text(account.email),
              ),
              ListTile(
                leading: const Icon(AppIcons.coinsFill),
                title: const Text('Currency'),
                subtitle: Text(account.currency),
              ),
              ListTile(
                leading: const Icon(AppIcons.shapesFill),
                title: const Text('Categories'),
                trailing: const Icon(AppIcons.caretRight),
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
                leading: const Icon(AppIcons.fileArrowDownFill),
                title: const Text('Import transactions'),
                trailing: const Icon(AppIcons.caretRight),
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
                leading: const Icon(AppIcons.exportFill),
                title: const Text('Export transactions'),
                trailing: const Icon(AppIcons.caretRight),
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
                leading: const Icon(AppIcons.trashFill),
                title: const Text('Recently deleted'),
                trailing: const Icon(AppIcons.caretRight),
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
            onPressed: state.busy ? null : () => _signOut(context),
            icon: const Icon(AppIcons.signOut),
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
          leading: Icon(AppIcons.circleHalfFill),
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
      leading: const Icon(AppIcons.bellFill),
      title: const Text('Reminders'),
      subtitle: Text(switch (state.settings) {
        null when state.error != null => 'Could not be read',
        null => 'Loading…',
        final settings when !settings.anyOn => 'Off',
        _ when state.blocked => 'Blocked by your phone',
        final settings when !settings.anyTimed => 'On for budgets',
        final settings => 'On, ${reminderTime(context, settings.minuteOfDay)}',
      }),
      trailing: const Icon(AppIcons.caretRight),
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
