import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/core/clock.dart';
import 'package:praigo_hangouts/domain/hangout_exceptions.dart';
import 'package:praigo_hangouts/models/hangout.dart';
import 'package:praigo_hangouts/state/auth_controller.dart';
import 'package:praigo_hangouts/state/feed_provider.dart';
import 'package:praigo_hangouts/state/hangouts_controller.dart';
import 'package:praigo_hangouts/state/providers.dart';

import '../fakes/fake_hangout_repository.dart';

void main() {
  late DateTime testNow;
  late FakeHangoutRepository fakeRepo;
  late StreamController<int> tickerController;
  late ProviderContainer container;

  Hangout makeHangout({
    required String id,
    DateTime? startTime,
    HangoutStatus status = HangoutStatus.upcoming,
    int maxPeople = 3,
    String creatorId = 'host',
    Set<String> attendeeIds = const {'host'},
  }) {
    return Hangout(
      id: id,
      title: 'Hangout $id',
      place: 'Cafe',
      startTime: startTime ?? testNow.add(const Duration(minutes: 30)),
      status: status,
      maxPeople: maxPeople,
      creatorId: creatorId,
      attendeeIds: attendeeIds,
    );
  }

  ProviderContainer createContainer({
    String userId = 'u1',
    List<Hangout> initialHangouts = const [],
  }) {
    fakeRepo = FakeHangoutRepository(
      actingUserId: userId,
      now: () => testNow,
      initialHangouts: initialHangouts,
    );
    tickerController = StreamController<int>.broadcast();

    return ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => testNow),
        tickerProvider.overrideWith((ref) => tickerController.stream),
        currentUserIdProvider.overrideWithValue(userId),
        hangoutRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
  }

  setUp(() {
    testNow = DateTime(2026, 12, 18, 18, 0);
  });

  tearDown(() async {
    container.dispose();
    fakeRepo.dispose();
    await tickerController.close();
  });

  group('HangoutsController', () {
    test(
      'join updates state optimistically before repository future completes',
      () async {
        container = createContainer(
          initialHangouts: [makeHangout(id: 'h1', maxPeople: 3)],
        );
        await container.read(hangoutsControllerProvider.future);

        final gate = Completer<void>();
        fakeRepo.onBeforeJoin = (_) => gate.future;

        final joinFuture = container
            .read(hangoutsControllerProvider.notifier)
            .join('h1');

        final optimistic = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(optimistic.spotsLeft, 1);
        expect(optimistic.isJoinedBy('u1'), isTrue);
        expect(container.read(pendingHangoutIdsProvider), {'h1'});

        gate.complete();
        await joinFuture;

        expect(container.read(pendingHangoutIdsProvider), isEmpty);
        final settled = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(settled.spotsLeft, 1);
        expect(settled.isJoinedBy('u1'), isTrue);
      },
    );

    test(
      'concurrency: last spot taken before join reaches server rolls back and refreshes full state',
      () async {
        container = createContainer(
          userId: 'u1',
          initialHangouts: [
            makeHangout(
              id: 'h1',
              maxPeople: 2,
              creatorId: 'host',
              attendeeIds: {'host'},
            ),
          ],
        );
        await container.read(hangoutsControllerProvider.future);

        final observedStates = <Hangout>[];
        final sub = container.listen(hangoutsControllerProvider, (_, next) {
          final list = next.value;
          if (list != null && list.isNotEmpty) {
            observedStates.add(list.single);
          }
        });

        // Another user grabs the last spot on the server before u1's RPC executes.
        fakeRepo.onBeforeJoin = (id) async {
          final current = fakeRepo.getHangout(id)!;
          fakeRepo.putHangout(
            current.copyWith(attendeeIds: {...current.attendeeIds, 'u2'}),
          );
        };

        // Gate the follow-up refresh so we can verify join() throws before refresh finishes.
        final refreshGate = Completer<void>();
        fakeRepo.onFetch = ({required from}) async {
          await refreshGate.future;
          return [fakeRepo.getHangout('h1')!];
        };

        await expectLater(
          container.read(hangoutsControllerProvider.notifier).join('h1'),
          throwsA(isA<HangoutFullException>()),
        );

        // Error reached caller and state rolled back while refresh is still in flight.
        expect(refreshGate.isCompleted, isFalse);
        expect(observedStates.length, 2);
        expect(observedStates[0].isJoinedBy('u1'), isTrue);
        expect(observedStates[1].attendeeIds, {'host'});
        expect(container.read(pendingHangoutIdsProvider), isEmpty);

        // Complete the follow-up refresh and verify full state with u2.
        refreshGate.complete();
        await Future<void>.delayed(Duration.zero);

        expect(observedStates.length, 3);
        expect(observedStates.last.isFull, isTrue);
        expect(observedStates.last.attendeeIds, {'host', 'u2'});

        sub.close();
      },
    );

    test(
      'double tap: two rapid join calls trigger exactly one repository call',
      () async {
        container = createContainer(
          initialHangouts: [makeHangout(id: 'h1', maxPeople: 4)],
        );
        await container.read(hangoutsControllerProvider.future);

        final gate = Completer<void>();
        fakeRepo.onBeforeJoin = (_) => gate.future;

        final notifier = container.read(hangoutsControllerProvider.notifier);
        final first = notifier.join('h1');
        final second = notifier.join('h1');

        expect(fakeRepo.joinCalls, 1);

        gate.complete();
        await Future.wait([first, second]);

        expect(fakeRepo.joinCalls, 1);
      },
    );

    test(
      'silent refresh while join is pending keeps optimistic version',
      () async {
        container = createContainer(
          initialHangouts: [makeHangout(id: 'h1', maxPeople: 3)],
        );
        await container.read(hangoutsControllerProvider.future);

        final gate = Completer<void>();
        fakeRepo.onBeforeJoin = (_) => gate.future;

        final notifier = container.read(hangoutsControllerProvider.notifier);
        final joinFuture = notifier.join('h1');

        // Server still has {'host'} because join hasn't completed on the server yet.
        await notifier.silentRefresh();

        final whilePending = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(whilePending.isJoinedBy('u1'), isTrue);
        expect(whilePending.spotsLeft, 1);
        expect(container.read(pendingHangoutIdsProvider), {'h1'});

        gate.complete();
        await joinFuture;

        final after = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(after.isJoinedBy('u1'), isTrue);
        expect(after.spotsLeft, 1);
      },
    );

    test('older fetch response arriving after newer one is ignored', () async {
      final initial = makeHangout(id: 'h1', maxPeople: 3);
      container = createContainer(initialHangouts: [initial]);
      await container.read(hangoutsControllerProvider.future);

      final olderFetch = Completer<List<Hangout>>();
      final newerFetch = Completer<List<Hangout>>();
      var callIndex = 0;

      fakeRepo.onFetch = ({required from}) {
        callIndex++;
        return callIndex == 1 ? olderFetch.future : newerFetch.future;
      };

      final notifier = container.read(hangoutsControllerProvider.notifier);
      final firstRefresh = notifier.silentRefresh();
      final secondRefresh = notifier.silentRefresh();

      final freshHangout = initial.copyWith(title: 'Fresh title');
      final staleHangout = initial.copyWith(title: 'Stale title');

      newerFetch.complete([freshHangout]);
      await secondRefresh;
      expect(
        container.read(hangoutsControllerProvider).requireValue.single.title,
        'Fresh title',
      );

      olderFetch.complete([staleHangout]);
      await firstRefresh;
      expect(
        container.read(hangoutsControllerProvider).requireValue.single.title,
        'Fresh title',
      );
    });

    test(
      'leave as creator throws locally without calling repository',
      () async {
        container = createContainer(
          userId: 'host',
          initialHangouts: [
            makeHangout(id: 'h1', creatorId: 'host', attendeeIds: {'host'}),
          ],
        );
        await container.read(hangoutsControllerProvider.future);

        await expectLater(
          container.read(hangoutsControllerProvider.notifier).leave('h1'),
          throwsA(isA<CreatorCannotLeaveException>()),
        );
        expect(fakeRepo.leaveCalls, 0);
      },
    );

    test(
      'tab providers group by stored status and sort correctly in all four tabs',
      () async {
        final upcomingLate = makeHangout(
          id: 'up_late',
          startTime: testNow.add(const Duration(minutes: 40)),
          status: HangoutStatus.upcoming,
        );
        final upcomingSoon = makeHangout(
          id: 'up_soon',
          startTime: testNow.add(const Duration(minutes: 10)),
          status: HangoutStatus.upcoming,
        );
        final ongoingEndsLater = makeHangout(
          id: 'on_later',
          startTime: testNow.subtract(const Duration(minutes: 10)),
          status: HangoutStatus.ongoing,
        ).copyWith(durationMinutes: 60);
        final ongoingEndsSooner = makeHangout(
          id: 'on_sooner',
          startTime: testNow.subtract(const Duration(minutes: 50)),
          status: HangoutStatus.ongoing,
        ).copyWith(durationMinutes: 60);
        final completedOld = makeHangout(
          id: 'comp_old',
          startTime: testNow.subtract(const Duration(hours: 3)),
          status: HangoutStatus.completed,
        ).copyWith(durationMinutes: 60);
        final endedRecent =
            makeHangout(
              id: 'ended_recent',
              startTime: testNow.subtract(const Duration(hours: 2)),
              status: HangoutStatus.ended,
            ).copyWith(
              durationMinutes: 60,
              endedAt: testNow.subtract(const Duration(hours: 1, minutes: 30)),
            );
        final cancelledOlder = makeHangout(
          id: 'cancelled_older',
          startTime: testNow.add(const Duration(minutes: 20)),
          status: HangoutStatus.cancelled,
        ).copyWith(cancelledAt: testNow.subtract(const Duration(minutes: 20)));
        final cancelledNewer = makeHangout(
          id: 'cancelled_newer',
          startTime: testNow.add(const Duration(minutes: 15)),
          status: HangoutStatus.cancelled,
        ).copyWith(cancelledAt: testNow.subtract(const Duration(minutes: 5)));

        container = createContainer(
          initialHangouts: [
            upcomingLate,
            upcomingSoon,
            ongoingEndsLater,
            ongoingEndsSooner,
            completedOld,
            endedRecent,
            cancelledOlder,
            cancelledNewer,
          ],
        );

        final subUp = container.listen(upcomingProvider, (_, _) {});
        final subOn = container.listen(ongoingProvider, (_, _) {});
        final subComp = container.listen(completedProvider, (_, _) {});
        final subCanc = container.listen(cancelledProvider, (_, _) {});
        await container.read(hangoutsControllerProvider.future);

        expect(container.read(upcomingProvider).requireValue.map((h) => h.id), [
          'up_soon',
          'up_late',
        ]);
        expect(container.read(ongoingProvider).requireValue.map((h) => h.id), [
          'on_sooner',
          'on_later',
        ]);
        expect(
          container.read(completedProvider).requireValue.map((h) => h.id),
          ['ended_recent', 'comp_old'],
        );
        expect(
          container.read(cancelledProvider).requireValue.map((h) => h.id),
          ['cancelled_newer', 'cancelled_older'],
        );

        subUp.close();
        subOn.close();
        subComp.close();
        subCanc.close();
      },
    );

    test(
      'cancel by host updates optimistically and moves to cancelled tab',
      () async {
        container = createContainer(
          userId: 'host',
          initialHangouts: [
            makeHangout(id: 'h1', creatorId: 'host', attendeeIds: {'host'}),
          ],
        );
        await container.read(hangoutsControllerProvider.future);

        final gate = Completer<void>();
        fakeRepo.onBeforeCancel = (_) => gate.future;

        final cancelFuture = container
            .read(hangoutsControllerProvider.notifier)
            .cancel('h1');

        final optimistic = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(optimistic.status, HangoutStatus.cancelled);
        expect(container.read(pendingHangoutIdsProvider), {'h1'});

        gate.complete();
        await cancelFuture;

        expect(container.read(pendingHangoutIdsProvider), isEmpty);
        expect(container.read(upcomingProvider).requireValue, isEmpty);
        expect(container.read(completedProvider).requireValue, isEmpty);
        expect(container.read(cancelledProvider).requireValue.single.id, 'h1');
        expect(fakeRepo.cancelCalls, 1);
      },
    );

    test(
      'end by host updates optimistically, moves to completed tab, and rolls back on error',
      () async {
        container = createContainer(
          userId: 'host',
          initialHangouts: [
            makeHangout(
              id: 'h1',
              creatorId: 'host',
              attendeeIds: {'host'},
              startTime: testNow.subtract(const Duration(minutes: 10)),
            ).copyWith(status: HangoutStatus.ongoing),
          ],
        );
        await container.read(hangoutsControllerProvider.future);

        // 1. Optimistic success path.
        final gate = Completer<void>();
        fakeRepo.onBeforeEnd = (_) => gate.future;

        final endFuture = container
            .read(hangoutsControllerProvider.notifier)
            .end('h1');

        final optimistic = container
            .read(hangoutsControllerProvider)
            .requireValue
            .single;
        expect(optimistic.status, HangoutStatus.ended);
        expect(container.read(pendingHangoutIdsProvider), {'h1'});

        gate.complete();
        await endFuture;

        expect(container.read(pendingHangoutIdsProvider), isEmpty);
        expect(container.read(ongoingProvider).requireValue, isEmpty);
        expect(container.read(completedProvider).requireValue.single.id, 'h1');
        expect(fakeRepo.endCalls, 1);

        // 2. Rollback path when server rejects end.
        fakeRepo.putHangout(
          makeHangout(
            id: 'h2',
            creatorId: 'host',
            attendeeIds: {'host'},
            startTime: testNow.subtract(const Duration(minutes: 10)),
          ).copyWith(status: HangoutStatus.ongoing),
        );
        await container.read(hangoutsControllerProvider.notifier).refresh();
        fakeRepo.onBeforeEnd = (_) async =>
            throw const HangoutNotOngoingException();

        await expectLater(
          container.read(hangoutsControllerProvider.notifier).end('h2'),
          throwsA(isA<HangoutNotOngoingException>()),
        );

        final rolledBack = container
            .read(hangoutsControllerProvider)
            .requireValue
            .firstWhere((h) => h.id == 'h2');
        expect(rolledBack.status, HangoutStatus.ongoing);
        expect(container.read(pendingHangoutIdsProvider), isEmpty);
      },
    );
  });
}
