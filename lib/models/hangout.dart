import 'dart:math' as math;

enum HangoutStatus {
  upcoming,
  ongoing,
  completed,
  ended,
  cancelled;

  static HangoutStatus fromDb(String value) {
    return switch (value) {
      'upcoming' => HangoutStatus.upcoming,
      'ongoing' => HangoutStatus.ongoing,
      'completed' => HangoutStatus.completed,
      'ended' => HangoutStatus.ended,
      'cancelled' => HangoutStatus.cancelled,
      _ => throw ArgumentError.value(value, 'value', 'Unknown HangoutStatus'),
    };
  }

  String toDb() => name;
}

/// An immutable hangout attendee entry.
class Attendee {
  Attendee({
    required this.userId,
    required this.displayName,
    required DateTime joinedAt,
  }) : joinedAt = joinedAt.isUtc ? joinedAt.toLocal() : joinedAt;

  final String userId;
  final String displayName;
  final DateTime joinedAt;

  Attendee copyWith({String? userId, String? displayName, DateTime? joinedAt}) {
    return Attendee(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Attendee &&
        other.userId == userId &&
        other.displayName == displayName &&
        other.joinedAt == joinedAt;
  }

  @override
  int get hashCode => Object.hash(userId, displayName, joinedAt);
}

/// An immutable hangout and its attendees.
class Hangout {
  Hangout({
    required this.id,
    required this.title,
    required this.place,
    required DateTime startTime,
    this.durationMinutes = 60,
    this.status = HangoutStatus.upcoming,
    DateTime? endedAt,
    DateTime? cancelledAt,
    required this.maxPeople,
    required this.creatorId,
    List<Attendee>? attendees,
    Set<String>? attendeeIds,
  }) : startTime = startTime.isUtc ? startTime.toLocal() : startTime,
       endedAt = endedAt == null
           ? null
           : (endedAt.isUtc ? endedAt.toLocal() : endedAt),
       cancelledAt = cancelledAt == null
           ? null
           : (cancelledAt.isUtc ? cancelledAt.toLocal() : cancelledAt),
       attendees = List<Attendee>.unmodifiable(
         attendees ??
             [
               for (final userId in attendeeIds ?? const <String>{})
                 Attendee(
                   userId: userId,
                   displayName: userId,
                   joinedAt: startTime.isUtc ? startTime.toLocal() : startTime,
                 ),
             ],
       );

  final String id;
  final String title;
  final String place;

  /// Local start time of the hangout.
  final DateTime startTime;
  final int durationMinutes;

  /// Server-stored lifecycle status.
  final HangoutStatus status;

  /// Local timestamp when the host ended the hangout early.
  final DateTime? endedAt;

  /// Local cancellation timestamp if cancelled by the host.
  final DateTime? cancelledAt;
  final int maxPeople;
  final String creatorId;
  final List<Attendee> attendees;

  /// Display end time computed from [startTime] + [durationMinutes].
  DateTime get endTime => startTime.add(Duration(minutes: durationMinutes));

  Set<String> get attendeeIds => {for (final a in attendees) a.userId};

  int get attendeeCount => attendees.length;

  int get spotsLeft => math.max(0, maxPeople - attendeeCount);

  bool get isFull => attendeeCount >= maxPeople;

  bool isJoinedBy(String userId) => attendees.any((a) => a.userId == userId);

  bool isHostedBy(String userId) => creatorId == userId;

  bool hasStarted(DateTime now) => !now.isBefore(startTime);

  Hangout copyWith({
    String? id,
    String? title,
    String? place,
    DateTime? startTime,
    int? durationMinutes,
    HangoutStatus? status,
    DateTime? endedAt,
    bool clearEndedAt = false,
    DateTime? cancelledAt,
    bool clearCancelledAt = false,
    int? maxPeople,
    String? creatorId,
    List<Attendee>? attendees,
    Set<String>? attendeeIds,
  }) {
    final resolvedStart = startTime ?? this.startTime;
    final List<Attendee> resolvedAttendees;
    if (attendees != null) {
      resolvedAttendees = attendees;
    } else if (attendeeIds != null) {
      final byId = {for (final a in this.attendees) a.userId: a};
      resolvedAttendees = [
        for (final userId in attendeeIds)
          byId[userId] ??
              Attendee(
                userId: userId,
                displayName: userId,
                joinedAt: resolvedStart,
              ),
      ];
    } else {
      resolvedAttendees = this.attendees;
    }

    return Hangout(
      id: id ?? this.id,
      title: title ?? this.title,
      place: place ?? this.place,
      startTime: resolvedStart,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      status: status ?? this.status,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      cancelledAt: clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
      maxPeople: maxPeople ?? this.maxPeople,
      creatorId: creatorId ?? this.creatorId,
      attendees: resolvedAttendees,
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
        other.durationMinutes == durationMinutes &&
        other.status == status &&
        other.endedAt == endedAt &&
        other.cancelledAt == cancelledAt &&
        other.maxPeople == maxPeople &&
        other.creatorId == creatorId &&
        _listEquals(other.attendees, attendees);
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    place,
    startTime,
    durationMinutes,
    status,
    endedAt,
    cancelledAt,
    maxPeople,
    creatorId,
    Object.hashAll(attendees),
  );
}

bool _listEquals(List<Attendee> a, List<Attendee> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
