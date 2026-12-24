import 'package:material_ui/material_ui.dart';

import '../core/view/presenter_builder.dart';
import '../features/auth/presenter/auth_presenter.dart';
import '../widgets/password_field.dart';

/// Explains what is lost and asks for the password before deleting. When the
/// account is gone, the app closes this screen and shows the sign-in form.
class DeleteAccountScreen extends StatefulWidget {
  final AuthPresenter presenter;
  const DeleteAccountScreen({super.key, required this.presenter});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _delete() {
    if (!_form.currentState!.validate()) return;
    widget.presenter.deleteAccount(_password.text);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenter,
    builder: (context, state) {
      final colors = Theme.of(context).colorScheme;
      return PopScope(
        // Leaving mid-request could hide whether the account was deleted.
        canPop: !state.busy,
        onPopInvokedWithResult: (popped, _) {
          // After a deletion, the sign-in form still has to show the notice.
          if (popped && widget.presenter.state.account != null) {
            widget.presenter.clearMessages();
          }
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Delete account')),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'This permanently deletes '
                          '${state.account?.email ?? 'your account'}, with all '
                          'its transactions, budgets and categories. '
                          'It cannot be undone.',
                        ),
                        const SizedBox(height: 24),
                        PasswordField(
                          key: const ValueKey('delete password'),
                          controller: _password,
                          isNew: false,
                          label: 'Enter your password to confirm',
                          onSubmitted: _delete,
                        ),
                        if (state.error case final error?)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                error,
                                style: TextStyle(color: colors.error),
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.error,
                            foregroundColor: colors.onError,
                          ),
                          onPressed: state.busy ? null : _delete,
                          child: Text(
                            state.busy ? 'One moment…' : 'Delete my account',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
