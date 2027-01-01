/// Per-field validation errors for creating a hangout.
class HangoutValidationErrors {
  const HangoutValidationErrors({
    this.title,
    this.place,
    this.maxPeople,
    this.startTime,
    this.durationMinutes,
  });

  final String? title;
  final String? place;
  final String? maxPeople;
  final String? startTime;
  final String? durationMinutes;

  bool get isValid =>
      title == null &&
      place == null &&
      maxPeople == null &&
      startTime == null &&
      durationMinutes == null;
}

/// Validation rules for creating a hangout.
class HangoutValidator {
  const HangoutValidator._();

  static const int maxTitleLength = 60;
  static const int maxPlaceLength = 80;
  static const int minPeople = 2;
  static const int maxPeopleLimit = 50;
  static const int minDurationMinutes = 15;
  static const int maxDurationMinutes = 480;
  static const Duration maxLeadTime = Duration(hours: 6);

  static String? validateTitle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Title is required.';
    }
    if (trimmed.length > maxTitleLength) {
      return 'Title must be $maxTitleLength characters or fewer.';
    }
    return null;
  }

  static String? validatePlace(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Place is required.';
    }
    if (trimmed.length > maxPlaceLength) {
      return 'Place must be $maxPlaceLength characters or fewer.';
    }
    return null;
  }

  static String? validateMaxPeople(int value) {
    if (value < minPeople || value > maxPeopleLimit) {
      return 'Max people must be between $minPeople and $maxPeopleLimit.';
    }
    return null;
  }

  static String? validateStartTime(
    DateTime startTime, {
    required DateTime now,
  }) {
    if (!startTime.isAfter(now)) {
      return 'Start time must be in the future.';
    }
    if (startTime.isAfter(now.add(maxLeadTime))) {
      return 'Start time must be within the next 6 hours.';
    }
    return null;
  }

  static String? validateDuration(int durationMinutes) {
    if (durationMinutes < minDurationMinutes ||
        durationMinutes > maxDurationMinutes) {
      return 'Duration must be between $minDurationMinutes and $maxDurationMinutes minutes.';
    }
    return null;
  }

  /// Resolves a picked wall-clock time (`hour`, `minute`) relative to [now].
  ///
  /// If that clock time today is earlier than [now], it rolls over to tomorrow
  /// (e.g., at 11 PM picking 1 AM resolves to tomorrow at 1 AM).
  static DateTime resolvePickedTime(
    DateTime now, {
    required int hour,
    required int minute,
  }) {
    final todayCandidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (todayCandidate.isBefore(now)) {
      return DateTime(now.year, now.month, now.day + 1, hour, minute);
    }
    return todayCandidate;
  }

  /// Resolves a picked end wall-clock time relative to [startTime].
  ///
  /// If the picked end clock time is earlier than or equal to [startTime],
  /// it rolls over to the next day.
  static DateTime resolvePickedEndTime({
    required DateTime startTime,
    required int hour,
    required int minute,
  }) {
    final sameDay = DateTime(
      startTime.year,
      startTime.month,
      startTime.day,
      hour,
      minute,
    );
    if (!sameDay.isAfter(startTime)) {
      return DateTime(
        startTime.year,
        startTime.month,
        startTime.day + 1,
        hour,
        minute,
      );
    }
    return sameDay;
  }

  static HangoutValidationErrors validate({
    required String title,
    required String place,
    required int maxPeople,
    required DateTime startTime,
    required DateTime now,
    int durationMinutes = 60,
  }) {
    return HangoutValidationErrors(
      title: validateTitle(title),
      place: validatePlace(place),
      maxPeople: validateMaxPeople(maxPeople),
      startTime: validateStartTime(startTime, now: now),
      durationMinutes: validateDuration(durationMinutes),
    );
  }
}
