/// Input payload for creating a new hangout.
class NewHangout {
  NewHangout({
    required this.title,
    required this.place,
    required DateTime startTime,
    required this.maxPeople,
  }) : startTime = startTime.isUtc ? startTime.toLocal() : startTime;

  final String title;
  final String place;

  /// Local start time of the hangout.
  final DateTime startTime;
  final int maxPeople;

  NewHangout copyWith({
    String? title,
    String? place,
    DateTime? startTime,
    int? maxPeople,
  }) {
    return NewHangout(
      title: title ?? this.title,
      place: place ?? this.place,
      startTime: startTime ?? this.startTime,
      maxPeople: maxPeople ?? this.maxPeople,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NewHangout &&
        other.title == title &&
        other.place == place &&
        other.startTime == startTime &&
        other.maxPeople == maxPeople;
  }

  @override
  int get hashCode => Object.hash(title, place, startTime, maxPeople);
}
