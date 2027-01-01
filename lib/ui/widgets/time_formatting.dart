import 'package:intl/intl.dart';

/// Formats a hangout start time as relative + absolute (e.g. "in 25 min · 6:40 PM")
/// or "Starting now" when less than 1 minute away.
String formatStartTime(DateTime startTime, {required DateTime now}) {
  final diff = startTime.difference(now);
  if (diff.inSeconds < 60) {
    return 'Starting now';
  }

  final absolute = DateFormat.jm().format(startTime);
  if (diff.inMinutes < 60) {
    return 'in ${diff.inMinutes} min · $absolute';
  }

  final hours = diff.inHours;
  final minutes = diff.inMinutes % 60;
  if (minutes == 0) {
    return 'in $hours hr · $absolute';
  }
  return 'in $hours hr $minutes min · $absolute';
}

/// Formats an end time such as "7:30 PM".
String formatEndTime(DateTime endTime) => DateFormat.jm().format(endTime);

/// Formats a start–end time range such as "6:30 PM – 7:30 PM".
String formatTimeRange(DateTime startTime, DateTime endTime) {
  final start = DateFormat.jm().format(startTime);
  final end = DateFormat.jm().format(endTime);
  return '$start – $end';
}

/// Formats duration in minutes as e.g. "45 min", "1 h", or "1 h 15 min".
String formatDurationLabel(int minutes) {
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (hours == 0) return '$mins min';
  if (mins == 0) return '$hours h';
  return '$hours h $mins min';
}

/// Formats spots left text for the hangout card badge.
String formatSpotsLeft(int spotsLeft) {
  if (spotsLeft <= 0) return 'Full';
  if (spotsLeft == 1) return '1 spot left';
  return '$spotsLeft spots left';
}
