import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../models/hangout.dart';
import 'hangouts_controller.dart';

AsyncValue<List<Hangout>> _deriveTab(
  Ref ref, {
  required bool Function(HangoutStatus status) include,
  required int Function(Hangout a, Hangout b) compare,
  int? limit,
}) {
  ref.watch(tickerProvider);
  final now = ref.watch(clockProvider)();
  final hangoutsAsync = ref.watch(hangoutsControllerProvider);

  return hangoutsAsync.whenData((hangouts) {
    final filtered =
        hangouts.where((h) => include(h.statusAt(now))).toList(growable: false)
          ..sort(compare);
    if (limit != null && filtered.length > limit) {
      return filtered.sublist(0, limit);
    }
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

/// Completed or cancelled hangouts, sorted descending by start time (max 50).
final completedProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  return _deriveTab(
    ref,
    include: (status) =>
        status == HangoutStatus.completed || status == HangoutStatus.cancelled,
    compare: (a, b) => b.startTime.compareTo(a.startTime),
    limit: 50,
  );
});
