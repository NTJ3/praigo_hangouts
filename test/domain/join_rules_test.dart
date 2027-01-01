import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/domain/hangout_exceptions.dart';
import 'package:praigo_hangouts/domain/join_rules.dart' as rules;
import 'package:praigo_hangouts/models/hangout.dart';

void main() {
  final now = DateTime(2026, 12, 18, 18, 0);
  final futureStart = now.add(const Duration(minutes: 30));

  Hangout makeHangout({
    int maxPeople = 3,
    String creatorId = 'host',
    Set<String> attendeeIds = const {'host'},
    DateTime? startTime,
    HangoutStatus status = HangoutStatus.upcoming,
    DateTime? cancelledAt,
    DateTime? endedAt,
  }) {
    return Hangout(
      id: 'h1',
      title: 'Coffee run',
      place: 'Blue Bottle',
      startTime: startTime ?? futureStart,
      status: status,
      cancelledAt: cancelledAt,
      endedAt: endedAt,
      maxPeople: maxPeople,
      creatorId: creatorId,
      attendeeIds: attendeeIds,
    );
  }

  group('join_rules', () {
    test('1. join adds the user and reduces spotsLeft by 1', () {
      final initial = makeHangout(maxPeople: 3);
      expect(initial.spotsLeft, 2);

      final updated = rules.join(initial, userId: 'u1', now: now);

      expect(updated.attendeeIds, {'host', 'u1'});
      expect(updated.spotsLeft, 1);
      expect(initial.attendeeIds, {'host'});
    });

    test(
      '2. joining a full hangout throws HangoutFullException and input is unchanged',
      () {
        final full = makeHangout(maxPeople: 2, attendeeIds: {'host', 'u1'});

        expect(
          () => rules.join(full, userId: 'u2', now: now),
          throwsA(isA<HangoutFullException>()),
        );
        expect(full.attendeeIds, {'host', 'u1'});
        expect(full.spotsLeft, 0);
      },
    );

    test('3. joining twice throws AlreadyJoinedException', () {
      final hangout = makeHangout(maxPeople: 4, attendeeIds: {'host', 'u1'});

      expect(
        () => rules.join(hangout, userId: 'u1', now: now),
        throwsA(isA<AlreadyJoinedException>()),
      );
    });

    test(
      '4. joining after start throws HangoutStartedException even if status is still upcoming',
      () {
        final laggedUpcoming = makeHangout(
          startTime: now,
          status: HangoutStatus.upcoming,
        );
        final ongoing = makeHangout(
          startTime: now.subtract(const Duration(minutes: 5)),
          status: HangoutStatus.ongoing,
        );

        expect(
          () => rules.join(laggedUpcoming, userId: 'u1', now: now),
          throwsA(isA<HangoutStartedException>()),
        );
        expect(
          () => rules.join(ongoing, userId: 'u1', now: now),
          throwsA(isA<HangoutStartedException>()),
        );
      },
    );

    test('5. leave frees a spot and the same user can join again', () {
      final joined = makeHangout(maxPeople: 2, attendeeIds: {'host', 'u1'});

      final afterLeave = rules.leave(joined, userId: 'u1', now: now);
      expect(afterLeave.attendeeIds, {'host'});
      expect(afterLeave.spotsLeft, 1);

      final rejoined = rules.join(afterLeave, userId: 'u1', now: now);
      expect(rejoined.attendeeIds, {'host', 'u1'});
      expect(rejoined.spotsLeft, 0);
    });

    test('6. leaving when not joined throws NotJoinedException', () {
      final hangout = makeHangout();

      expect(
        () => rules.leave(hangout, userId: 'u1', now: now),
        throwsA(isA<NotJoinedException>()),
      );
    });

    test('7. creator leaving throws CreatorCannotLeaveException', () {
      final hangout = makeHangout(creatorId: 'host', attendeeIds: {'host'});

      expect(
        () => rules.leave(hangout, userId: 'host', now: now),
        throwsA(isA<CreatorCannotLeaveException>()),
      );
    });

    test(
      '8. last spot: user A joins successfully, then user B throws HangoutFullException',
      () {
        final oneSpotLeft = makeHangout(maxPeople: 2);

        final afterA = rules.join(oneSpotLeft, userId: 'userA', now: now);
        expect(afterA.isFull, isTrue);
        expect(afterA.spotsLeft, 0);

        expect(
          () => rules.join(afterA, userId: 'userB', now: now),
          throwsA(isA<HangoutFullException>()),
        );
      },
    );

    test(
      '9. already joined user on a full hangout gets AlreadyJoinedException',
      () {
        final full = makeHangout(maxPeople: 2, attendeeIds: {'host', 'u1'});

        expect(
          () => rules.join(full, userId: 'u1', now: now),
          throwsA(isA<AlreadyJoinedException>()),
        );
      },
    );

    test(
      '10. joining or leaving a cancelled hangout throws HangoutCancelledException',
      () {
        final cancelled = makeHangout(
          attendeeIds: {'host', 'u1'},
          status: HangoutStatus.cancelled,
          cancelledAt: now.subtract(const Duration(minutes: 1)),
        );

        expect(
          () => rules.join(cancelled, userId: 'u2', now: now),
          throwsA(isA<HangoutCancelledException>()),
        );
        expect(
          () => rules.leave(cancelled, userId: 'u1', now: now),
          throwsA(isA<HangoutCancelledException>()),
        );
      },
    );

    test(
      '11. leaving when status is upcoming but start time passed throws HangoutStartedException',
      () {
        final lagged = makeHangout(
          attendeeIds: {'host', 'u1'},
          startTime: now,
          status: HangoutStatus.upcoming,
        );

        expect(
          () => rules.leave(lagged, userId: 'u1', now: now),
          throwsA(isA<HangoutStartedException>()),
        );
      },
    );

    test('12. host can cancel an upcoming hangout', () {
      final hangout = makeHangout(creatorId: 'host', attendeeIds: {'host'});

      final cancelled = rules.cancel(hangout, userId: 'host', now: now);

      expect(cancelled.status, HangoutStatus.cancelled);
      expect(cancelled.cancelledAt, now);
    });

    test('13. non-host cannot cancel (NotHostException)', () {
      final hangout = makeHangout(
        creatorId: 'host',
        attendeeIds: {'host', 'u1'},
      );

      expect(
        () => rules.cancel(hangout, userId: 'u1', now: now),
        throwsA(isA<NotHostException>()),
      );
    });

    test(
      '14. cannot cancel after start or when not upcoming (HangoutStartedException)',
      () {
        final lagged = makeHangout(
          creatorId: 'host',
          startTime: now,
          status: HangoutStatus.upcoming,
        );
        final ongoing = makeHangout(
          creatorId: 'host',
          startTime: now.subtract(const Duration(minutes: 5)),
          status: HangoutStatus.ongoing,
        );

        expect(
          () => rules.cancel(lagged, userId: 'host', now: now),
          throwsA(isA<HangoutStartedException>()),
        );
        expect(
          () => rules.cancel(ongoing, userId: 'host', now: now),
          throwsA(isA<HangoutStartedException>()),
        );
      },
    );

    test('15. cannot cancel an already-cancelled hangout', () {
      final cancelled = makeHangout(
        creatorId: 'host',
        status: HangoutStatus.cancelled,
        cancelledAt: now.subtract(const Duration(minutes: 1)),
      );

      expect(
        () => rules.cancel(cancelled, userId: 'host', now: now),
        throwsA(isA<HangoutCancelledException>()),
      );
    });

    test(
      '16. host can end ongoing hangout or upcoming hangout once start time passed',
      () {
        final ongoing = makeHangout(
          creatorId: 'host',
          startTime: now.subtract(const Duration(minutes: 10)),
          status: HangoutStatus.ongoing,
        );
        final laggedUpcoming = makeHangout(
          creatorId: 'host',
          startTime: now,
          status: HangoutStatus.upcoming,
        );

        final ended1 = rules.end(ongoing, userId: 'host', now: now);
        expect(ended1.status, HangoutStatus.ended);
        expect(ended1.endedAt, now);

        final ended2 = rules.end(laggedUpcoming, userId: 'host', now: now);
        expect(ended2.status, HangoutStatus.ended);
        expect(ended2.endedAt, now);
      },
    );

    test(
      '17. non-host cannot end hangout and cannot end upcoming/completed/cancelled',
      () {
        final ongoing = makeHangout(
          creatorId: 'host',
          startTime: now.subtract(const Duration(minutes: 10)),
          status: HangoutStatus.ongoing,
        );
        final upcoming = makeHangout(creatorId: 'host');
        final completed = makeHangout(
          creatorId: 'host',
          status: HangoutStatus.completed,
        );

        expect(
          () => rules.end(ongoing, userId: 'u1', now: now),
          throwsA(isA<NotHostException>()),
        );
        expect(
          () => rules.end(upcoming, userId: 'host', now: now),
          throwsA(isA<HangoutNotOngoingException>()),
        );
        expect(
          () => rules.end(completed, userId: 'host', now: now),
          throwsA(isA<HangoutNotOngoingException>()),
        );
      },
    );
  });
}
