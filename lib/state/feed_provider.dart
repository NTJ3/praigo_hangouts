import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/hangout.dart';
import 'hangouts_controller.dart';

AsyncValue<List<Hangout>> _deriveTab(
  Ref ref, {
  required bool Function(HangoutStatus status) include,
  required int Function(Hangout a, Hangout b) compare,
}) {
  final hangoutsAsync = ref.watch(hangoutsControllerProvider);

  return hangoutsAsync.whenData((hangouts) {
    final filtered =
        hangouts.where((h) => include(h.status)).toList(growable: false)
          ..sort(compare);
    return filtered;
  });
}

/// Upcoming hangouts, sorted ascending by start time.
final upcomingProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  return _deriveTab(
    ref,
    include: (status) => status == HangoutStatus.upcoming,
    compare: (a, b) => a.startTime.compareTo(b.startTime),
  );
});

/// Ongoing hangouts, sorted ascending by end time.
final ongoingProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  return _deriveTab(
    ref,
    include: (status) => status == HangoutStatus.ongoing,
    compare: (a, b) => a.endTime.compareTo(b.endTime),
  );
});

/// Completed and ended hangouts, sorted descending by start time.
final completedProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  return _deriveTab(
    ref,
    include: (status) =>
        status == HangoutStatus.completed || status == HangoutStatus.ended,
    compare: (a, b) => b.startTime.compareTo(a.startTime),
  );
});

/// Cancelled hangouts, sorted descending by cancellation timestamp.
final cancelledProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  return _deriveTab(
    ref,
    include: (status) => status == HangoutStatus.cancelled,
    compare: (a, b) =>
        (b.cancelledAt ?? b.startTime).compareTo(a.cancelledAt ?? a.startTime),
  );
});
