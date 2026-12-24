import 'package:material_ui/material_ui.dart';

import '../features/auth/presenter/auth_presenter.dart';

/// Shown while the saved session is checked, with a retry if that fails.
class StartScreen extends StatelessWidget {
  final AuthPresenter presenter;
  const StartScreen({super.key, required this.presenter});

  @override
  Widget build(BuildContext context) {
    final error = presenter.state.error;
    return Scaffold(
      body: Center(
        child: error == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: presenter.restore,
                      child: const Text('Try again'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: presenter.signOut,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
