import 'package:material_ui/material_ui.dart';

import '../features/auth/model/auth_input_rules.dart';

/// Password input with a show or hide button. [isNew] applies the rules for
/// choosing a password, rather than entering an existing one.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final bool isNew;
  final String label;
  final VoidCallback onSubmitted;
  const PasswordField({
    super.key,
    required this.controller,
    required this.isNew,
    required this.onSubmitted,
    this.label = 'Password',
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _obscure,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    onFieldSubmitted: (_) => widget.onSubmitted(),
    decoration: InputDecoration(
      labelText: widget.label,
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _obscure = !_obscure),
        icon: Icon(
          _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: widget.isNew
        ? AuthInputRules.newPassword
        : AuthInputRules.password,
  );
}
