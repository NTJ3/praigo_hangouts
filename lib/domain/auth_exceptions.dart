/// Base exception for authentication failures mapped to user-friendly messages.
sealed class AppAuthException implements Exception {
  const AppAuthException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

final class InvalidCredentialsException extends AppAuthException {
  const InvalidCredentialsException() : super('Wrong email or password.');
}

final class UserAlreadyRegisteredException extends AppAuthException {
  const UserAlreadyRegisteredException()
      : super('An account with this email already exists. Sign in instead.');
}

final class WeakPasswordException extends AppAuthException {
  const WeakPasswordException()
      : super('Password must be at least 6 characters.');
}

final class AuthNetworkException extends AppAuthException {
  const AuthNetworkException() : super('No connection. Please try again.');
}

final class UnknownAuthException extends AppAuthException {
  const UnknownAuthException()
      : super('Something went wrong. Please try again.');
}
