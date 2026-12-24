import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/auth/model/account.dart';
import '../features/auth/model/auth_input_rules.dart';
import '../features/auth/presenter/auth_presenter.dart';
import '../widgets/password_field.dart';
import 'password_reset_screen.dart';

class AuthScreen extends StatefulWidget {
  final AuthPresenter presenter;
  const AuthScreen({super.key, required this.presenter});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  String? _currency = 'MYR';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _setRegister(bool value) {
    setState(() => _register = value);
    _form.currentState?.reset();
    widget.presenter.clearMessages();
  }

  void _forgotPassword() {
    widget.presenter.clearMessages();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PasswordResetScreen(
          presenter: widget.presenter,
          email: _email.text.trim(),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (widget.presenter.state.busy || !_form.currentState!.validate()) return;
    if (!_register) {
      await widget.presenter.signIn(_email.text, _password.text);
      return;
    }
    await widget.presenter.signUp(
      SignUpDraft(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        currency: _currency,
      ),
    );
    // Waiting for email confirmation: the next step is signing in.
    if (mounted && widget.presenter.state.notice != null) {
      _password.clear();
      setState(() => _register = false);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenter,
    builder: (context, state) => Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _cover(context),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Form(
                            key: _form,
                            child: AutofillGroup(
                              child: _fields(context, state),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _cover(BuildContext context) => Container(
    color: cover,
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.savings_rounded, color: onCoverMuted, size: 32),
        const SizedBox(height: 40),
        Text(
          appName,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: onCover),
        ),
        const SizedBox(height: 4),
        const Text(
          'What came in, what went out and what is left',
          style: TextStyle(color: onCoverMuted),
        ),
      ],
    ),
  );

  Widget _fields(BuildContext context, AuthState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _register ? 'Create your account' : 'Sign in to your account',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 24),
      if (_register) ...[
        TextFormField(
          key: const ValueKey('name'),
          controller: _name,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(labelText: 'Your name'),
          validator: AuthInputRules.name,
        ),
        const SizedBox(height: 16),
      ],
      TextFormField(
        key: const ValueKey('email'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email address'),
        validator: AuthInputRules.email,
      ),
      const SizedBox(height: 16),
      PasswordField(
        key: const ValueKey('password'),
        controller: _password,
        isNew: _register,
        onSubmitted: _submit,
      ),
      if (_register) ...[
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _currency,
          decoration: const InputDecoration(
            labelText: 'Currency',
            helperText: 'This cannot be changed later',
          ),
          items: [
            for (final code in AuthInputRules.currencies)
              DropdownMenuItem(value: code, child: Text(code)),
          ],
          onChanged: (value) => _currency = value,
          validator: AuthInputRules.currency,
        ),
      ],
      if (state.error ?? state.notice case final message?)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: TextStyle(
                color: state.error == null
                    ? green
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: state.busy ? null : _submit,
        child: Text(
          state.busy
              ? 'One moment…'
              : _register
              ? 'Create account'
              : 'Sign in',
        ),
      ),
      const SizedBox(height: 8),
      if (!_register)
        TextButton(
          onPressed: state.busy ? null : _forgotPassword,
          child: const Text('Forgot password?'),
        ),
      TextButton(
        onPressed: state.busy ? null : () => _setRegister(!_register),
        child: Text(
          _register
              ? 'Already have an account? Sign in'
              : 'New here? Create an account',
        ),
      ),
    ],
  );
}
