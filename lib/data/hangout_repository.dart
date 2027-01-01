import '../models/hangout.dart';
import '../models/new_hangout.dart';

/// Persistence and realtime contract for hangouts.
abstract interface class HangoutRepository {
  Future<List<Hangout>> fetchHangouts({required DateTime from});

  Future<void> create(NewHangout input);

  Future<void> join(String hangoutId);

  Future<void> leave(String hangoutId);

  Future<void> cancel(String hangoutId);

  Future<void> endHangout(String hangoutId);

  /// Emits whenever hangouts or attendees change.
  Stream<void> changes();
}
