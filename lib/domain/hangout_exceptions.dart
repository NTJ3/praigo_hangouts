/// Base exception for all domain and repository hangout failures.
sealed class HangoutException implements Exception {
  const HangoutException(this.message);

  /// User-facing error message suitable for SnackBars and inline errors.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

final class HangoutFullException extends HangoutException {
  const HangoutFullException() : super('This hangout just filled up.');
}

final class AlreadyJoinedException extends HangoutException {
  const AlreadyJoinedException() : super("You're already in.");
}

final class NotJoinedException extends HangoutException {
  const NotJoinedException() : super("You're not in this hangout.");
}

final class HangoutStartedException extends HangoutException {
  const HangoutStartedException() : super('This hangout has already started.');
}

final class HangoutCancelledException extends HangoutException {
  const HangoutCancelledException() : super('This hangout was cancelled.');
}

final class NotHostException extends HangoutException {
  const NotHostException() : super('Only the host can cancel this hangout.');
}

final class AlreadyCancelledException extends HangoutException {
  const AlreadyCancelledException()
    : super('This hangout is already cancelled.');
}

final class InvalidStatusTransitionException extends HangoutException {
  const InvalidStatusTransitionException()
    : super('This action is not allowed right now.');
}

final class HangoutNotOngoingException extends HangoutException {
  const HangoutNotOngoingException() : super("This hangout isn't live.");
}

final class CreatorCannotLeaveException extends HangoutException {
  const CreatorCannotLeaveException()
    : super("Hosts can't leave their own hangout.");
}

final class HangoutNotFoundException extends HangoutException {
  const HangoutNotFoundException() : super('This hangout no longer exists.');
}

final class NotAuthenticatedException extends HangoutException {
  const NotAuthenticatedException() : super('Please sign in to continue.');
}

final class StartTimeInPastException extends HangoutException {
  const StartTimeInPastException() : super('Start time must be in the future.');
}

final class StartTimeTooFarException extends HangoutException {
  const StartTimeTooFarException()
    : super('Start time must be within the next 6 hours.');
}

final class NetworkException extends HangoutException {
  const NetworkException() : super('No connection. Please try again.');
}

final class UnknownHangoutException extends HangoutException {
  const UnknownHangoutException([
    super.message = 'Something went wrong. Please try again.',
  ]);
}
