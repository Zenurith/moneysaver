import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/auth/model/auth_input_rules.dart';
import '../features/auth/presenter/auth_presenter.dart';
import '../widgets/password_field.dart';

/// Emails a code, then asks for it together with a new password.
class PasswordResetScreen extends StatefulWidget {
  final AuthPresenter presenter;
  final String email;
  const PasswordResetScreen({
    super.key,
    required this.presenter,
    this.email = '',
  });

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // When resending, the empty code and password are not a problem yet.
    if (!_codeSent && !_form.currentState!.validate()) return;
    final sent = await widget.presenter.sendResetCode(_email.text);
    if (sent && mounted) {
      _code.clear();
      setState(() => _codeSent = true);
    }
  }

  Future<void> _reset() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final done = await widget.presenter.resetPassword(
      email: _email.text,
      code: _code.text,
      password: _password.text,
    );
    if (!done || !mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Password changed')));
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenter,
    builder: (context, state) => PopScope(
      // Leaving mid-request could hide whether the password changed.
      canPop: !state.busy,
      onPopInvokedWithResult: (popped, _) {
        if (popped) widget.presenter.cancelReset();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Reset password')),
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
                    children: _codeSent
                        ? _codeStep(context, state)
                        : _emailStep(context, state),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _emailStep(BuildContext context, AuthState state) => [
    const Text('Enter your email and we will send you a code.'),
    const SizedBox(height: 16),
    TextFormField(
      key: const ValueKey('reset email'),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      decoration: const InputDecoration(labelText: 'Email address'),
      validator: AuthInputRules.email,
      onFieldSubmitted: (_) => _send(),
    ),
    _message(context, state),
    const SizedBox(height: 24),
    FilledButton(
      onPressed: state.busy ? null : _send,
      child: Text(state.busy ? 'One moment…' : 'Send code'),
    ),
  ];

  List<Widget> _codeStep(BuildContext context, AuthState state) => [
    Text('Enter the code sent to ${_email.text.trim()}.'),
    _message(context, state),
    const SizedBox(height: 16),
    TextFormField(
      key: const ValueKey('reset code'),
      controller: _code,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.oneTimeCode],
      decoration: const InputDecoration(labelText: 'Code'),
      validator: AuthInputRules.resetCode,
    ),
    const SizedBox(height: 16),
    PasswordField(
      key: const ValueKey('new password'),
      controller: _password,
      isNew: true,
      label: 'New password',
      onSubmitted: _reset,
    ),
    const SizedBox(height: 24),
    FilledButton(
      onPressed: state.busy ? null : _reset,
      child: Text(state.busy ? 'One moment…' : 'Change password'),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: state.busy ? null : _send,
      child: const Text('Send a new code'),
    ),
    TextButton(
      onPressed: state.busy
          ? null
          : () {
              widget.presenter.cancelReset();
              setState(() => _codeSent = false);
            },
      child: const Text('Use a different email'),
    ),
  ];

  Widget _message(BuildContext context, AuthState state) {
    final message = state.error ?? state.notice;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: TextStyle(
            color: state.error == null
                ? context.colors.positive
                : Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    );
  }
}
