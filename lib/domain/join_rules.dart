import '../models/hangout.dart';
import 'hangout_exceptions.dart';

/// Pure join/leave rules shared by optimistic UI updates and the fake repo.
///
/// Check order matters so callers receive the most specific feedback first.
Hangout join(
  Hangout hangout, {
  required String userId,
  required DateTime now,
}) {
  if (hangout.hasStarted(now)) {
    throw const HangoutStartedException();
  }
  if (hangout.isJoinedBy(userId)) {
    throw const AlreadyJoinedException();
  }
  if (hangout.isFull) {
    throw const HangoutFullException();
  }

  return hangout.copyWith(
    attendeeIds: {...hangout.attendeeIds, userId},
  );
}

/// Pure leave rule matching the server's check order.
Hangout leave(
  Hangout hangout, {
  required String userId,
  required DateTime now,
}) {
  if (hangout.isHostedBy(userId)) {
    throw const CreatorCannotLeaveException();
  }
  if (hangout.hasStarted(now)) {
    throw const HangoutStartedException();
  }
  if (!hangout.isJoinedBy(userId)) {
    throw const NotJoinedException();
  }

  return hangout.copyWith(
    attendeeIds: hangout.attendeeIds.where((id) => id != userId).toSet(),
  );
}
