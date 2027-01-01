import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/domain/hangout_validator.dart';

void main() {
  final now = DateTime(2026, 12, 18, 23, 0); // 11:00 PM

  group('HangoutValidator', () {
    test('valid input returns no errors', () {
      final errors = HangoutValidator.validate(
        title: '  Late night ramen  ',
        place: '  Ichiran  ',
        maxPeople: 4,
        startTime: now.add(const Duration(minutes: 30)),
        now: now,
      );

      expect(errors.isValid, isTrue);
      expect(errors.title, isNull);
      expect(errors.place, isNull);
      expect(errors.maxPeople, isNull);
      expect(errors.startTime, isNull);
    });

    test('empty or whitespace-only title fails', () {
      expect(HangoutValidator.validateTitle(''), isNotNull);
      expect(HangoutValidator.validateTitle('   '), isNotNull);
    });

    test('title over 60 characters fails after trimming', () {
      final maxOk = 'a' * 60;
      final tooLong = 'a' * 61;

      expect(HangoutValidator.validateTitle('  $maxOk  '), isNull);
      expect(HangoutValidator.validateTitle(tooLong), isNotNull);
    });

    test('empty or whitespace-only place fails', () {
      expect(HangoutValidator.validatePlace(''), isNotNull);
      expect(HangoutValidator.validatePlace('   '), isNotNull);
    });

    test('place over 80 characters fails after trimming', () {
      final maxOk = 'b' * 80;
      final tooLong = 'b' * 81;

      expect(HangoutValidator.validatePlace('  $maxOk  '), isNull);
      expect(HangoutValidator.validatePlace(tooLong), isNotNull);
    });

    test('max people must be between 2 and 50 inclusive', () {
      expect(HangoutValidator.validateMaxPeople(1), isNotNull);
      expect(HangoutValidator.validateMaxPeople(2), isNull);
      expect(HangoutValidator.validateMaxPeople(50), isNull);
      expect(HangoutValidator.validateMaxPeople(51), isNotNull);
    });

    test('start time in the past or equal to now fails', () {
      expect(
        HangoutValidator.validateStartTime(
          now.subtract(const Duration(minutes: 1)),
          now: now,
        ),
        isNotNull,
      );
      expect(HangoutValidator.validateStartTime(now, now: now), isNotNull);
    });

    test('start time more than 6 hours ahead fails', () {
      expect(
        HangoutValidator.validateStartTime(
          now.add(const Duration(hours: 6)),
          now: now,
        ),
        isNull,
      );
      expect(
        HangoutValidator.validateStartTime(
          now.add(const Duration(hours: 6, minutes: 1)),
          now: now,
        ),
        isNotNull,
      );
    });

    test('duration must be between 15 and 480 minutes inclusive', () {
      expect(HangoutValidator.validateDuration(14), isNotNull);
      expect(HangoutValidator.validateDuration(15), isNull);
      expect(HangoutValidator.validateDuration(480), isNull);
      expect(HangoutValidator.validateDuration(481), isNotNull);
    });

    test('end-time picker rolls over midnight and rejects equal start/end over 480 min', () {
      final lateStart = DateTime(2026, 12, 18, 23, 0); // 11:00 PM

      // Picking 12:30 AM rolls to next day 12:30 AM (90 min -> valid).
      final rolloverEnd = HangoutValidator.resolvePickedEndTime(
        startTime: lateStart,
        hour: 0,
        minute: 30,
      );
      expect(rolloverEnd, DateTime(2026, 12, 19, 0, 30));
      final rolloverMinutes = rolloverEnd.difference(lateStart).inMinutes;
      expect(rolloverMinutes, 90);
      expect(HangoutValidator.validateDuration(rolloverMinutes), isNull);

      // Picking 11:00 PM (equal to start) rolls to next day 11:00 PM (1440 min -> invalid > 480).
      final equalEnd = HangoutValidator.resolvePickedEndTime(
        startTime: lateStart,
        hour: 23,
        minute: 0,
      );
      expect(equalEnd, DateTime(2026, 12, 19, 23, 0));
      final equalMinutes = equalEnd.difference(lateStart).inMinutes;
      expect(equalMinutes, 1440);
      expect(HangoutValidator.validateDuration(equalMinutes), isNotNull);
    });

    test(
      'end-time picker rolls over midnight and rejects equal start/end over 480 min',
      () {
        final lateStart = DateTime(2026, 12, 18, 23, 0); // 11:00 PM

        // Picking 12:30 AM rolls to next day 12:30 AM (90 min -> valid).
        final rolloverEnd = HangoutValidator.resolvePickedEndTime(
          startTime: lateStart,
          hour: 0,
          minute: 30,
        );
        expect(rolloverEnd, DateTime(2026, 12, 19, 0, 30));
        final rolloverMinutes = rolloverEnd.difference(lateStart).inMinutes;
        expect(rolloverMinutes, 90);
        expect(HangoutValidator.validateDuration(rolloverMinutes), isNull);

        // Picking 11:00 PM (equal to start) rolls to next day 11:00 PM (1440 min -> invalid > 480).
        final equalEnd = HangoutValidator.resolvePickedEndTime(
          startTime: lateStart,
          hour: 23,
          minute: 0,
        );
        expect(equalEnd, DateTime(2026, 12, 19, 23, 0));
        final equalMinutes = equalEnd.difference(lateStart).inMinutes;
        expect(equalMinutes, 1440);
        expect(HangoutValidator.validateDuration(equalMinutes), isNotNull);
      },
    );

    test(
      'picked time earlier than now rolls over to tomorrow and is validated',
      () {
        // At 11:00 PM, picking 1:00 AM resolves to tomorrow 1:00 AM (+2h -> valid).
        final twoHoursAhead = HangoutValidator.resolvePickedTime(
          now,
          hour: 1,
          minute: 0,
        );
        expect(twoHoursAhead, DateTime(2026, 12, 19, 1, 0));
        expect(
          HangoutValidator.validateStartTime(twoHoursAhead, now: now),
          isNull,
        );

        // At 11:00 PM, picking 10:00 AM resolves to tomorrow 10:00 AM (+11h -> invalid).
        final elevenHoursAhead = HangoutValidator.resolvePickedTime(
          now,
          hour: 10,
          minute: 0,
        );
        expect(elevenHoursAhead, DateTime(2026, 12, 19, 10, 0));
        expect(
          HangoutValidator.validateStartTime(elevenHoursAhead, now: now),
          isNotNull,
        );
      },
    );
  });
}
