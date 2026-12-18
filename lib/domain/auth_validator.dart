/// Per-field validation errors for sign-in and account creation forms.
class AuthValidationErrors {
  const AuthValidationErrors({
    this.email,
    this.password,
    this.confirmPassword,
  });

  final String? email;
  final String? password;
  final String? confirmPassword;

  bool get isValid =>
      email == null && password == null && confirmPassword == null;
}

/// Pure Dart validation for email/password authentication forms.
class AuthValidator {
  const AuthValidator._();

  static const int minPasswordLength = 6;
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? validateEmail(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Email is required.';
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String raw) {
    if (raw.isEmpty) {
      return 'Password is required.';
    }
    if (raw.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters.';
    }
    return null;
  }

  static String? validateConfirmPassword(
    String password,
    String confirmPassword,
  ) {
    if (confirmPassword != password) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static AuthValidationErrors validateSignIn({
    required String email,
    required String password,
  }) {
    return AuthValidationErrors(
      email: validateEmail(email),
      password: validatePassword(password),
    );
  }

  static AuthValidationErrors validateSignUp({
    required String email,
    required String password,
    required String confirmPassword,
  }) {
    return AuthValidationErrors(
      email: validateEmail(email),
      password: validatePassword(password),
      confirmPassword: validateConfirmPassword(password, confirmPassword),
    );
  }
}
