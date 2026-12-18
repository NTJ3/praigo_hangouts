import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Function returning the current local [DateTime].
typedef Clock = DateTime Function();

/// Single source of truth for current time across the app.
///
/// Overridden in tests with a fixed or controllable clock.
final clockProvider = Provider<Clock>((ref) {
  return DateTime.now;
});

/// Emits every 30 seconds so time-sensitive UI and feed filtering update
/// automatically as hangouts approach or pass their start time.
final tickerProvider = StreamProvider<int>((ref) {
  return Stream<int>.periodic(const Duration(seconds: 30), (tick) => tick);
});
