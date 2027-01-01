import '../models/hangout.dart';

/// Mirrors the PostgreSQL status transition trigger in pure Dart.
bool canTransition(HangoutStatus from, HangoutStatus to) {
  return switch ((from, to)) {
    (HangoutStatus.upcoming, HangoutStatus.ongoing) => true,
    (HangoutStatus.upcoming, HangoutStatus.cancelled) => true,
    (HangoutStatus.ongoing, HangoutStatus.completed) => true,
    (HangoutStatus.ongoing, HangoutStatus.ended) => true,
    _ => false,
  };
}
