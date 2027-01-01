import '../models/hangout.dart';
import 'hangout_exceptions.dart';

/// Pure join/leave/cancel/end rules shared by optimistic UI and the fake repo.
///
/// Check order matters so callers receive the most specific feedback first.
Hangout join(
  Hangout hangout, {
  required String userId,
  required DateTime now,
  String? displayName,
}) {
  if (hangout.status == HangoutStatus.cancelled ||
      hangout.cancelledAt != null) {
    throw const HangoutCancelledException();
  }
  if (hangout.status != HangoutStatus.upcoming || hangout.hasStarted(now)) {
    throw const HangoutStartedException();
  }
  if (hangout.isJoinedBy(userId)) {
    throw const AlreadyJoinedException();
  }
  if (hangout.isFull) {
    throw const HangoutFullException();
  }

  return hangout.copyWith(
    attendees: [
      ...hangout.attendees,
      Attendee(
        userId: userId,
        displayName: displayName ?? userId,
        joinedAt: now,
      ),
    ],
  );
}

/// Pure leave rule matching the server's check order.
Hangout leave(
  Hangout hangout, {
  required String userId,
  required DateTime now,
}) {
  if (hangout.status == HangoutStatus.cancelled ||
      hangout.cancelledAt != null) {
    throw const HangoutCancelledException();
  }
  if (hangout.status != HangoutStatus.upcoming || hangout.hasStarted(now)) {
    throw const HangoutStartedException();
  }
  if (hangout.isHostedBy(userId)) {
    throw const CreatorCannotLeaveException();
  }
  if (!hangout.isJoinedBy(userId)) {
    throw const NotJoinedException();
  }

  return hangout.copyWith(
    attendees: hangout.attendees
        .where((attendee) => attendee.userId != userId)
        .toList(growable: false),
  );
}

/// Pure host-cancel rule matching the server's check order.
Hangout cancel(
  Hangout hangout, {
  required String userId,
  required DateTime now,
}) {
  if (!hangout.isHostedBy(userId)) {
    throw const NotHostException();
  }
  if (hangout.status == HangoutStatus.cancelled ||
      hangout.cancelledAt != null) {
    throw const HangoutCancelledException();
  }
  if (hangout.status != HangoutStatus.upcoming || hangout.hasStarted(now)) {
    throw const HangoutStartedException();
  }

  return hangout.copyWith(status: HangoutStatus.cancelled, cancelledAt: now);
}

/// Pure host-end rule: allowed while ongoing, or upcoming once start time passed.
Hangout end(Hangout hangout, {required String userId, required DateTime now}) {
  if (!hangout.isHostedBy(userId)) {
    throw const NotHostException();
  }
  final isLive =
      hangout.status == HangoutStatus.ongoing ||
      (hangout.status == HangoutStatus.upcoming && hangout.hasStarted(now));
  if (!isLive) {
    throw const HangoutNotOngoingException();
  }

  return hangout.copyWith(status: HangoutStatus.ended, endedAt: now);
}
