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

/// Formats spots left text for the hangout card badge.
String formatSpotsLeft(int spotsLeft) {
  if (spotsLeft <= 0) return 'Full';
  if (spotsLeft == 1) return '1 spot left';
  return '$spotsLeft spots left';
}
