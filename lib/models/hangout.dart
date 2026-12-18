import 'dart:math' as math;

/// An immutable upcoming hangout and its current attendee IDs.
class Hangout {
  Hangout({
    required this.id,
    required this.title,
    required this.place,
    required DateTime startTime,
    required this.maxPeople,
    required this.creatorId,
    required Set<String> attendeeIds,
  })  : startTime = startTime.isUtc ? startTime.toLocal() : startTime,
        attendeeIds = Set<String>.unmodifiable(attendeeIds);

  final String id;
  final String title;
  final String place;

  /// Local start time of the hangout.
  final DateTime startTime;
  final int maxPeople;
  final String creatorId;
  final Set<String> attendeeIds;

  int get attendeeCount => attendeeIds.length;

  int get spotsLeft => math.max(0, maxPeople - attendeeCount);

  bool get isFull => attendeeCount >= maxPeople;

  bool isJoinedBy(String userId) => attendeeIds.contains(userId);

  bool isHostedBy(String userId) => creatorId == userId;

  bool hasStarted(DateTime now) => !now.isBefore(startTime);

  Hangout copyWith({
    String? id,
    String? title,
    String? place,
    DateTime? startTime,
    int? maxPeople,
    String? creatorId,
    Set<String>? attendeeIds,
  }) {
    return Hangout(
      id: id ?? this.id,
      title: title ?? this.title,
      place: place ?? this.place,
      startTime: startTime ?? this.startTime,
      maxPeople: maxPeople ?? this.maxPeople,
      creatorId: creatorId ?? this.creatorId,
      attendeeIds: attendeeIds ?? this.attendeeIds,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Hangout &&
        other.id == id &&
        other.title == title &&
        other.place == place &&
        other.startTime == startTime &&
        other.maxPeople == maxPeople &&
        other.creatorId == creatorId &&
        _setEquals(other.attendeeIds, attendeeIds);
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        place,
        startTime,
        maxPeople,
        creatorId,
        Object.hashAllUnordered(attendeeIds),
      );
}

bool _setEquals(Set<String> a, Set<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  return a.containsAll(b);
}
