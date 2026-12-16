import 'package:campushub/module_app/validation/password_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts passwords without required character types', () {
    for (final password in [
      'CampusHub1!',
      'lantern meadow river',
      'LANTERNMEADOW',
    ]) {
      expect(PasswordPolicy.validate(password), isNull);
    }
  });

  test('rejects empty, blank and short passwords', () {
    for (final password in ['', '        ', 'short']) {
      expect(PasswordPolicy.validate(password), isNotNull);
    }
  });
}
