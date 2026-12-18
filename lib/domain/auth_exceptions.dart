/// Base exception for authentication failures mapped to user-friendly messages.
sealed class AppAuthException implements Exception {
  const AppAuthException(this.message, {this.rawError});

  final String message;
  final String? rawError;

  @override
  String toString() => '$runtimeType: $message';
}

final class InvalidCredentialsException extends AppAuthException {
  const InvalidCredentialsException({super.rawError})
      : super('Wrong email or password.');
}

final class UserAlreadyRegisteredException extends AppAuthException {
  const UserAlreadyRegisteredException({super.rawError})
      : super('An account with this email already exists. Sign in instead.');
}

final class WeakPasswordException extends AppAuthException {
  const WeakPasswordException({super.rawError})
      : super('Password must be at least 6 characters.');
}

final class AuthNetworkException extends AppAuthException {
  const AuthNetworkException({super.rawError})
      : super('No connection. Please try again.');
}

final class UnknownAuthException extends AppAuthException {
  const UnknownAuthException({super.rawError})
      : super('Something went wrong. Please try again.');
}
