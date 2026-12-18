import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/domain/auth_validator.dart';

void main() {
  group('AuthValidator', () {
    test('email requires non-empty valid format', () {
      expect(AuthValidator.validateEmail(''), isNotNull);
      expect(AuthValidator.validateEmail('   '), isNotNull);
      expect(AuthValidator.validateEmail('not-an-email'), isNotNull);
      expect(AuthValidator.validateEmail('alex@campus'), isNotNull);
      expect(AuthValidator.validateEmail('  alex@campus.edu  '), isNull);
    });

    test('password requires at least 6 characters', () {
      expect(AuthValidator.validatePassword(''), isNotNull);
      expect(AuthValidator.validatePassword('12345'), isNotNull);
      expect(AuthValidator.validatePassword('123456'), isNull);
    });

    test('confirm password must match password on sign up', () {
      final mismatched = AuthValidator.validateSignUp(
        email: 'alex@campus.edu',
        password: 'secret1',
        confirmPassword: 'secret2',
      );
      expect(mismatched.isValid, isFalse);
      expect(mismatched.email, isNull);
      expect(mismatched.password, isNull);
      expect(mismatched.confirmPassword, isNotNull);

      final matched = AuthValidator.validateSignUp(
        email: 'alex@campus.edu',
        password: 'secret1',
        confirmPassword: 'secret1',
      );
      expect(matched.isValid, isTrue);
    });
  });
}
