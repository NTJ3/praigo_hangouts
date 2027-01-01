import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/hangout_exceptions.dart';

const Map<String, HangoutException> _postgrestCodeToException = {
  'hangout_full': HangoutFullException(),
  'already_joined': AlreadyJoinedException(),
  'not_joined': NotJoinedException(),
  'already_started': HangoutStartedException(),
  'hangout_cancelled': HangoutCancelledException(),
  'not_host': NotHostException(),
  'already_cancelled': AlreadyCancelledException(),
  'invalid_status_transition': InvalidStatusTransitionException(),
  'not_ongoing': HangoutNotOngoingException(),
  'creator_cannot_leave': CreatorCannotLeaveException(),
  'not_found': HangoutNotFoundException(),
  'not_authenticated': NotAuthenticatedException(),
  'start_time_in_past': StartTimeInPastException(),
  'start_time_too_far': StartTimeTooFarException(),
};

/// Maps raw Supabase/network errors into domain [HangoutException]s so no
/// transport or database details leak past the repository boundary.
HangoutException mapSupabaseError(Object error) {
  if (error is HangoutException) {
    return error;
  }

  if (error is PostgrestException) {
    final msg = error.message.trim();
    for (final entry in _postgrestCodeToException.entries) {
      if (msg == entry.key || msg.contains(entry.key)) {
        return entry.value;
      }
    }
    return const UnknownHangoutException();
  }

  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is HandshakeException ||
      error is AuthRetryableFetchException ||
      error.runtimeType.toString().contains('ClientException')) {
    return const NetworkException();
  }

  return const UnknownHangoutException();
}
