import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/models/hangout.dart';

void main() {
  final start = DateTime(2026, 12, 29, 19, 0);
  const durationMinutes = 60;
  final end = start.add(const Duration(minutes: durationMinutes));

  Hangout makeHangout({DateTime? cancelledAt}) {
    return Hangout(
      id: 'h1',
      title: 'Coffee',
      place: 'Cafe',
      startTime: start,
      durationMinutes: durationMinutes,
      cancelledAt: cancelledAt,
      maxPeople: 4,
      creatorId: 'host',
      attendeeIds: const {'host'},
    );
  }

  group('Hangout.statusAt', () {
    test('just before start is upcoming', () {
      final hangout = makeHangout();
      expect(
        hangout.statusAt(start.subtract(const Duration(seconds: 1))),
        HangoutStatus.upcoming,
      );
    });

    test('exactly at start is ongoing', () {
      final hangout = makeHangout();
      expect(hangout.statusAt(start), HangoutStatus.ongoing);
    });

    test('just before end is ongoing', () {
      final hangout = makeHangout();
      expect(
        hangout.statusAt(end.subtract(const Duration(seconds: 1))),
        HangoutStatus.ongoing,
      );
    });

    test('exactly at end is completed', () {
      final hangout = makeHangout();
      expect(hangout.statusAt(end), HangoutStatus.completed);
    });

    test('cancelled overrides upcoming, ongoing, and completed times', () {
      final hangout = makeHangout(
        cancelledAt: start.subtract(const Duration(minutes: 10)),
      );
      expect(
        hangout.statusAt(start.subtract(const Duration(minutes: 5))),
        HangoutStatus.cancelled,
      );
      expect(hangout.statusAt(start), HangoutStatus.cancelled);
      expect(hangout.statusAt(end), HangoutStatus.cancelled);
    });
  });
}
