import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/core/clock.dart';
import 'package:praigo_hangouts/models/app_user.dart';
import 'package:praigo_hangouts/models/hangout.dart';
import 'package:praigo_hangouts/state/auth_controller.dart';
import 'package:praigo_hangouts/state/providers.dart';
import 'package:praigo_hangouts/ui/feed/feed_screen.dart';

import '../fakes/fake_hangout_repository.dart';

void main() {
  final testNow = DateTime(2026, 12, 18, 18, 0);

  Widget buildTestApp(FakeHangoutRepository fakeRepo, AppUser user) {
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => testNow),
        tickerProvider.overrideWith((ref) => const Stream<int>.empty()),
        currentUserProvider.overrideWithValue(user),
        hangoutRepositoryProvider.overrideWithValue(fakeRepo),
      ],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const FeedScreen(),
      ),
    );
  }

  testWidgets(
    'tap Join updates spots chip and button becomes Leave; full hangout button is disabled',
    (tester) async {
      final openHangout = Hangout(
        id: 'h1',
        title: 'Coffee walk',
        place: 'Blue Bottle',
        startTime: testNow.add(const Duration(minutes: 25)),
        maxPeople: 3,
        creatorId: 'host1',
        attendeeIds: {'host1'},
      );
      final fullHangout = Hangout(
        id: 'h2',
        title: 'Board games',
        place: 'Game Haus',
        startTime: testNow.add(const Duration(minutes: 45)),
        maxPeople: 2,
        creatorId: 'host2',
        attendeeIds: {'host2', 'other'},
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'user_a1b2',
        now: () => testNow,
        initialHangouts: [openHangout, fullHangout],
      );
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(fakeRepo, const AppUser(id: 'user_a1b2', isGuest: true)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Happening soon'), findsOneWidget);
      expect(find.text('Guest · a1b2'), findsOneWidget);
      expect(find.text('Coffee walk'), findsOneWidget);
      expect(find.text('2 spots left'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);

      // Full hangout has a disabled "Full" button.
      final fullButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Full'),
      );
      expect(fullButton.onPressed, isNull);

      // Tap Join on the open hangout.
      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pumpAndSettle();

      expect(find.text('1 spot left'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Leave'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join'), findsNothing);
      expect(fakeRepo.joinCalls, 1);

      // Tap Leave to verify symmetric update.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Leave'));
      await tester.pumpAndSettle();

      expect(find.text('2 spots left'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join'), findsOneWidget);
      expect(fakeRepo.leaveCalls, 1);
    },
  );

  testWidgets(
    'concurrent join conflict shows SnackBar and updates card to Full',
    (tester) async {
      final lastSpotHangout = Hangout(
        id: 'h1',
        title: 'Ramen',
        place: 'Ichiran',
        startTime: testNow.add(const Duration(minutes: 20)),
        maxPeople: 2,
        creatorId: 'host',
        attendeeIds: {'host'},
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'u1',
        now: () => testNow,
        initialHangouts: [lastSpotHangout],
      );
      fakeRepo.onBeforeJoin = (id) async {
        final current = fakeRepo.getHangout(id)!;
        fakeRepo.putHangout(
          current.copyWith(attendeeIds: {...current.attendeeIds, 'u2'}),
        );
      };
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(
          fakeRepo,
          const AppUser(id: 'u1', email: 'u1@campus.edu', isGuest: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('u1@campus.edu'), findsOneWidget);
      expect(find.text('1 spot left'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pumpAndSettle();

      expect(find.text('This hangout just filled up.'), findsOneWidget);
      final fullButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Full'),
      );
      expect(fullButton.onPressed, isNull);
    },
  );

  testWidgets(
    'non-attendee tapping completed card sees SnackBar; attendee opens detail screen with attendee list',
    (tester) async {
      final completedWithoutMe = Hangout(
        id: 'c1',
        title: 'Morning Yoga',
        place: 'Quad',
        startTime: testNow.subtract(const Duration(hours: 2)),
        durationMinutes: 60,
        status: HangoutStatus.completed,
        maxPeople: 6,
        creatorId: 'host1',
        attendees: [
          Attendee(
            userId: 'host1',
            displayName: 'host1@campus.edu',
            joinedAt: testNow.subtract(const Duration(hours: 3)),
          ),
        ],
      );
      final completedWithMe = Hangout(
        id: 'c2',
        title: 'Study Jam',
        place: 'Library',
        startTime: testNow.subtract(const Duration(hours: 3)),
        durationMinutes: 60,
        status: HangoutStatus.completed,
        maxPeople: 6,
        creatorId: 'host2',
        attendees: [
          Attendee(
            userId: 'host2',
            displayName: 'host2@campus.edu',
            joinedAt: testNow.subtract(const Duration(hours: 4)),
          ),
          Attendee(
            userId: 'u1',
            displayName: 'u1@campus.edu',
            joinedAt: testNow.subtract(const Duration(hours: 3, minutes: 30)),
          ),
        ],
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'u1',
        now: () => testNow,
        initialHangouts: [completedWithoutMe, completedWithMe],
      );
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(
          fakeRepo,
          const AppUser(id: 'u1', email: 'u1@campus.edu', isGuest: false),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Completed tab.
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();

      expect(find.text('Morning Yoga'), findsOneWidget);
      expect(find.text('Study Jam'), findsOneWidget);

      // Non-attendee taps Morning Yoga -> SnackBar, stays on list.
      await tester.tap(find.text('Morning Yoga'));
      await tester.pumpAndSettle();

      expect(
        find.text('Only people who joined this hangout can open it.'),
        findsOneWidget,
      );
      expect(find.text('Hangout details'), findsNothing);

      // Attendee taps Study Jam -> navigates to detail screen with attendee list.
      await tester.tap(find.text('Study Jam'));
      await tester.pumpAndSettle();

      expect(find.text('Hangout details'), findsOneWidget);
      expect(find.text('2 going'), findsOneWidget);
      expect(find.text('host2@campus.edu'), findsOneWidget);
      expect(find.text('u1@campus.edu'), findsOneWidget);
      expect(find.text('Host'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
    },
  );

  testWidgets(
    'completed and ended render same Completed chip in Completed tab; cancelled shows only in Cancelled tab',
    (tester) async {
      final completed = Hangout(
        id: 'c1',
        title: 'Normal Finish',
        place: 'Cafe',
        startTime: testNow.subtract(const Duration(hours: 2)),
        durationMinutes: 60,
        status: HangoutStatus.completed,
        maxPeople: 4,
        creatorId: 'host',
        attendeeIds: const {'host'},
      );
      final endedEarly = Hangout(
        id: 'e1',
        title: 'Early Finish',
        place: 'Park',
        startTime: testNow.subtract(const Duration(hours: 1)),
        durationMinutes: 60,
        status: HangoutStatus.ended,
        endedAt: testNow.subtract(const Duration(minutes: 20)),
        maxPeople: 4,
        creatorId: 'host',
        attendeeIds: const {'host'},
      );
      final cancelled = Hangout(
        id: 'x1',
        title: 'Rained Out',
        place: 'Court',
        startTime: testNow.add(const Duration(hours: 1)),
        status: HangoutStatus.cancelled,
        cancelledAt: testNow.subtract(const Duration(minutes: 5)),
        maxPeople: 4,
        creatorId: 'host',
        attendeeIds: const {'host'},
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'u1',
        now: () => testNow,
        initialHangouts: [completed, endedEarly, cancelled],
      );
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(fakeRepo, const AppUser(id: 'u1', isGuest: true)),
      );
      await tester.pumpAndSettle();

      // Completed tab shows both completed and ended with "Completed" chip, not cancelled.
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();

      expect(find.text('Normal Finish'), findsOneWidget);
      expect(find.text('Early Finish'), findsOneWidget);
      expect(find.text('Rained Out'), findsNothing);
      expect(find.widgetWithText(Chip, 'Completed'), findsNWidgets(2));

      // Cancelled tab shows only the cancelled hangout with "Cancelled" chip.
      await tester.tap(find.text('Cancelled'));
      await tester.pumpAndSettle();

      expect(find.text('Rained Out'), findsOneWidget);
      expect(find.text('Normal Finish'), findsNothing);
      expect(find.widgetWithText(Chip, 'Cancelled'), findsOneWidget);
    },
  );

  testWidgets(
    'host cancels upcoming hangout from detail screen after confirmation',
    (tester) async {
      final myHangout = Hangout(
        id: 'h1',
        title: 'Sunset Run',
        place: 'Lake',
        startTime: testNow.add(const Duration(minutes: 30)),
        status: HangoutStatus.upcoming,
        maxPeople: 4,
        creatorId: 'host1',
        attendees: [
          Attendee(
            userId: 'host1',
            displayName: 'host1@campus.edu',
            joinedAt: testNow.subtract(const Duration(minutes: 5)),
          ),
        ],
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'host1',
        now: () => testNow,
        initialHangouts: [myHangout],
      );
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(
          fakeRepo,
          const AppUser(id: 'host1', email: 'host1@campus.edu', isGuest: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sunset Run'));
      await tester.pumpAndSettle();

      expect(find.text('End hangout'), findsNothing);
      await tester.tap(find.text('Cancel hangout'));
      await tester.pumpAndSettle();

      expect(find.text('Cancel hangout?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel hangout'));
      await tester.pumpAndSettle();

      expect(fakeRepo.cancelCalls, 1);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Cancel hangout'), findsNothing);
    },
  );

  testWidgets(
    'host sees End hangout only on ongoing hangout and confirms early end',
    (tester) async {
      final ongoingMine = Hangout(
        id: 'on1',
        title: 'Board Games Live',
        place: 'Student Union',
        startTime: testNow.subtract(const Duration(minutes: 15)),
        durationMinutes: 90,
        status: HangoutStatus.ongoing,
        maxPeople: 6,
        creatorId: 'host1',
        attendees: [
          Attendee(
            userId: 'host1',
            displayName: 'host1@campus.edu',
            joinedAt: testNow.subtract(const Duration(minutes: 30)),
          ),
        ],
      );

      final fakeRepo = FakeHangoutRepository(
        actingUserId: 'host1',
        now: () => testNow,
        initialHangouts: [ongoingMine],
      );
      addTearDown(fakeRepo.dispose);

      await tester.pumpWidget(
        buildTestApp(
          fakeRepo,
          const AppUser(id: 'host1', email: 'host1@campus.edu', isGuest: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ongoing'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Board Games Live'));
      await tester.pumpAndSettle();

      expect(find.text('End hangout'), findsOneWidget);
      expect(find.text('Cancel hangout'), findsNothing);

      await tester.tap(find.text('End hangout'));
      await tester.pumpAndSettle();

      expect(find.text('End hangout?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'End hangout'));
      await tester.pumpAndSettle();

      expect(fakeRepo.endCalls, 1);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Ended early by host'), findsOneWidget);
      expect(find.text('End hangout'), findsNothing);
    },
  );
}
