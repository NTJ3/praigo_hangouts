import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../models/hangout.dart';
import 'hangouts_controller.dart';

/// Upcoming hangouts within `(now, now + 6h]`, sorted ascending by start time.
///
/// Recomputes automatically whenever [tickerProvider] emits (every 30s),
/// dropping hangouts as soon as they start.
final feedProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  ref.watch(tickerProvider);
  final now = ref.watch(clockProvider)();
  final maxTime = now.add(const Duration(hours: 6));
  final hangoutsAsync = ref.watch(hangoutsControllerProvider);

  return hangoutsAsync.whenData((hangouts) {
    final visible =
        hangouts
            .where(
              (h) => h.startTime.isAfter(now) && !h.startTime.isAfter(maxTime),
            )
            .toList(growable: false)
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return visible;
  });
});
