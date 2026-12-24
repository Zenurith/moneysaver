class Account {
  final String id, name, email, currency;
  const Account({
    required this.id,
    required this.name,
    required this.email,
    required this.currency,
  });
}

class SignUpDraft {
  final String name, email, password;
  final String? currency;
  const SignUpDraft({
    required this.name,
    required this.email,
    required this.password,
    required this.currency,
  });
}
