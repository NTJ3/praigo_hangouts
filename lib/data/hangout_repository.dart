import '../models/hangout.dart';
import '../models/new_hangout.dart';

/// Persistence and realtime contract for hangouts.
abstract interface class HangoutRepository {
  Future<List<Hangout>> fetchUpcoming({
    required DateTime from,
    required DateTime to,
  });

  Future<void> create(NewHangout input);

  Future<void> join(String hangoutId);

  Future<void> leave(String hangoutId);

  /// Emits whenever hangouts or attendees change.
  Stream<void> changes();
}
