import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import 'categories_screen.dart';
import 'delete_account_screen.dart';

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
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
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
              ],
            ),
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
}
