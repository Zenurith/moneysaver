abstract final class AuthInputRules {
  static const currencies = ['EUR', 'GBP', 'MYR', 'SGD', 'USD'];

  static String? name(String? value) {
    final length = (value ?? '').trim().length;
    if (length == 0) return 'Enter your name';
    return length > 80 ? 'Use at most 80 characters' : null;
  }

  static String? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((value ?? '').trim())
      ? null
      : 'Enter a valid email';

  static String? password(String? value) =>
      (value ?? '').isEmpty ? 'Enter your password' : null;

  static String? newPassword(String? value) =>
      (value ?? '').length < 8 ? 'Use at least 8 characters' : null;

  static String? currency(String? value) =>
      currencies.contains(value) ? null : 'Choose your currency';
}
