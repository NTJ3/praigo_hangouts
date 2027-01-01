import 'dart:async';

import 'package:praigo_hangouts/data/hangout_repository.dart';
import 'package:praigo_hangouts/domain/hangout_exceptions.dart';
import 'package:praigo_hangouts/domain/join_rules.dart' as rules;
import 'package:praigo_hangouts/models/hangout.dart';
import 'package:praigo_hangouts/models/new_hangout.dart';

/// In-memory [HangoutRepository] for deterministic unit and widget tests.
class FakeHangoutRepository implements HangoutRepository {
  FakeHangoutRepository({
    required this.actingUserId,
    required this.now,
    this.actingDisplayName,
    List<Hangout> initialHangouts = const [],
  }) {
    for (final hangout in initialHangouts) {
      _hangouts[hangout.id] = hangout;
    }
  }

  String actingUserId;
  String? actingDisplayName;
  DateTime Function() now;

  final Map<String, Hangout> _hangouts = {};
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();
  int _nextId = 1;

  int fetchCalls = 0;
  int createCalls = 0;
  int joinCalls = 0;
  int leaveCalls = 0;
  int cancelCalls = 0;
  int endCalls = 0;

  /// Optional test hooks for simulating latency, races, or server errors.
  Future<List<Hangout>> Function({required DateTime from})? onFetch;
  Future<void> Function(String hangoutId)? onBeforeJoin;
  Future<void> Function(String hangoutId)? onBeforeLeave;
  Future<void> Function(String hangoutId)? onBeforeCancel;
  Future<void> Function(String hangoutId)? onBeforeEnd;
  HangoutException? createError;

  @override
  Future<List<Hangout>> fetchHangouts({required DateTime from}) async {
    fetchCalls++;
    final customFetch = onFetch;
    if (customFetch != null) {
      return customFetch(from: from);
    }
    return _hangouts.values
        .where(
          (h) =>
              h.status == HangoutStatus.upcoming ||
              h.status == HangoutStatus.ongoing ||
              !h.startTime.isBefore(from),
        )
        .toList(growable: false)
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  @override
  Future<void> create(NewHangout input) async {
    createCalls++;
    if (createError != null) {
      throw createError!;
    }
    final currentNow = now();
    if (!input.startTime.isAfter(currentNow)) {
      throw const StartTimeInPastException();
    }
    if (input.startTime.isAfter(currentNow.add(const Duration(hours: 6)))) {
      throw const StartTimeTooFarException();
    }

    final id = 'fake_${_nextId++}';
    _hangouts[id] = Hangout(
      id: id,
      title: input.title.trim(),
      place: input.place.trim(),
      startTime: input.startTime,
      durationMinutes: input.durationMinutes,
      status: HangoutStatus.upcoming,
      maxPeople: input.maxPeople,
      creatorId: actingUserId,
      attendees: [
        Attendee(
          userId: actingUserId,
          displayName: actingDisplayName ?? actingUserId,
          joinedAt: currentNow,
        ),
      ],
    );
    emitChange();
  }

  @override
  Future<void> join(String hangoutId) async {
    joinCalls++;
    if (onBeforeJoin != null) {
      await onBeforeJoin!(hangoutId);
    }
    final existing = _hangouts[hangoutId];
    if (existing == null) {
      throw const HangoutNotFoundException();
    }
    final updated = rules.join(
      existing,
      userId: actingUserId,
      now: now(),
      displayName: actingDisplayName ?? actingUserId,
    );
    _hangouts[hangoutId] = updated;
    emitChange();
  }

  @override
  Future<void> leave(String hangoutId) async {
    leaveCalls++;
    if (onBeforeLeave != null) {
      await onBeforeLeave!(hangoutId);
    }
    final existing = _hangouts[hangoutId];
    if (existing == null) {
      throw const HangoutNotFoundException();
    }
    final updated = rules.leave(existing, userId: actingUserId, now: now());
    _hangouts[hangoutId] = updated;
    emitChange();
  }

  @override
  Future<void> cancel(String hangoutId) async {
    cancelCalls++;
    if (onBeforeCancel != null) {
      await onBeforeCancel!(hangoutId);
    }
    final existing = _hangouts[hangoutId];
    if (existing == null) {
      throw const HangoutNotFoundException();
    }
    final updated = rules.cancel(existing, userId: actingUserId, now: now());
    _hangouts[hangoutId] = updated;
    emitChange();
  }

  @override
  Future<void> endHangout(String hangoutId) async {
    endCalls++;
    if (onBeforeEnd != null) {
      await onBeforeEnd!(hangoutId);
    }
    final existing = _hangouts[hangoutId];
    if (existing == null) {
      throw const HangoutNotFoundException();
    }
    final updated = rules.end(existing, userId: actingUserId, now: now());
    _hangouts[hangoutId] = updated;
    emitChange();
  }

  @override
  Stream<void> changes() => _changesController.stream;

  void emitChange() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  void putHangout(Hangout hangout) {
    _hangouts[hangout.id] = hangout;
  }

  Hangout? getHangout(String id) => _hangouts[id];

  void dispose() {
    _changesController.close();
  }
}
