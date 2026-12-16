abstract final class PasswordPolicy {
  static const String requirements = 'Use at least 8 characters.';

  static String? validate(String? rawValue) {
    final value = rawValue ?? '';
    if (value.trim().isEmpty) return 'Please enter a password';
    if (value.runes.length < 8) return 'Use at least 8 characters';
    return null;
  }
}
