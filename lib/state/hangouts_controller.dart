import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../data/hangout_repository.dart';
import '../domain/hangout_exceptions.dart';
import '../domain/join_rules.dart' as rules;
import '../models/hangout.dart';
import 'auth_controller.dart';
import 'providers.dart';

/// Tracks hangout IDs with an in-flight join/leave request to block double-taps
/// and protect optimistic state from being overwritten by stale refreshes.
class PendingHangoutIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void add(String id) {
    if (state.contains(id)) return;
    state = {...state, id};
  }

  void remove(String id) {
    if (!state.contains(id)) return;
    state = state.where((item) => item != id).toSet();
  }

  void clear() {
    if (state.isEmpty) return;
    state = const <String>{};
  }
}

final pendingHangoutIdsProvider =
    NotifierProvider<PendingHangoutIdsNotifier, Set<String>>(
      PendingHangoutIdsNotifier.new,
    );

/// Manages upcoming hangouts, realtime updates, optimistic join/leave, and rollback.
class HangoutsController extends AsyncNotifier<List<Hangout>> {
  int _fetchGeneration = 0;
  Timer? _debounceTimer;
  StreamSubscription<void>? _changesSubscription;

  @override
  FutureOr<List<Hangout>> build() async {
    final repository = ref.watch(hangoutRepositoryProvider);

    _debounceTimer?.cancel();
    _changesSubscription?.cancel();

    ref.onDispose(() {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _changesSubscription?.cancel();
      _changesSubscription = null;
    });

    _changesSubscription = repository.changes().listen(
      (_) {
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 300), () {
          if (ref.mounted) unawaited(silentRefresh());
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Realtime error: $error');
      },
    );

    final generation = ++_fetchGeneration;
    final hangouts = await _fetchWindow(repository);
    // If a newer fetch happened while build was awaiting, keep generation order consistent.
    if (generation != _fetchGeneration && state.hasValue) {
      return state.requireValue;
    }
    return hangouts;
  }

  Future<List<Hangout>> _fetchWindow(HangoutRepository repository) {
    final now = ref.read(clockProvider)();
    return repository.fetchHangouts(
      from: now.subtract(const Duration(days: 7)),
    );
  }

  /// Fetches fresh data and updates state without flashing [AsyncLoading].
  Future<void> silentRefresh() async {
    await _refreshInternal(rethrowOnError: false);
  }

  /// Pull-to-refresh entry point.
  Future<void> refresh() async {
    await _refreshInternal(rethrowOnError: true);
  }

  /// Retries after an initial load error.
  Future<void> retry() async {
    state = const AsyncLoading();
    final generation = ++_fetchGeneration;
    final repository = ref.read(hangoutRepositoryProvider);
    try {
      final fetched = await _fetchWindow(repository);
      if (!ref.mounted || generation != _fetchGeneration) return;
      state = AsyncData(_mergeWithPendingOptimistic(fetched));
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _fetchGeneration) return;
      state = AsyncError(error, stackTrace);
    }
  }

  Future<void> _refreshInternal({required bool rethrowOnError}) async {
    final generation = ++_fetchGeneration;
    final repository = ref.read(hangoutRepositoryProvider);
    try {
      final fetched = await _fetchWindow(repository);
      if (!ref.mounted || generation != _fetchGeneration) return;
      state = AsyncData(_mergeWithPendingOptimistic(fetched));
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _fetchGeneration) return;
      if (!state.hasValue) {
        state = AsyncError(error, stackTrace);
      }
      if (rethrowOnError) rethrow;
    }
  }

  List<Hangout> _mergeWithPendingOptimistic(List<Hangout> fetched) {
    final pendingIds = ref.read(pendingHangoutIdsProvider);
    if (pendingIds.isEmpty) {
      return fetched;
    }

    final currentById = {
      for (final item in state.value ?? const <Hangout>[]) item.id: item,
    };

    return fetched
        .map((serverHangout) {
          if (pendingIds.contains(serverHangout.id)) {
            return currentById[serverHangout.id] ?? serverHangout;
          }
          return serverHangout;
        })
        .toList(growable: false);
  }

  Future<void> join(String id) {
    final user = ref.read(currentUserProvider);
    final userId = ref.read(currentUserIdProvider);
    final displayName = user == null
        ? userId
        : (!user.isGuest && user.email != null && user.email!.isNotEmpty
              ? user.email!
              : 'Guest · ${user.id.length <= 4 ? user.id : user.id.substring(user.id.length - 4)}');

    return _mutateMembership(
      id,
      applyLocal: (hangout, uid, now) =>
          rules.join(hangout, userId: uid, now: now, displayName: displayName),
      callRemote: (repository, hangoutId) => repository.join(hangoutId),
    );
  }

  Future<void> leave(String id) {
    return _mutateMembership(
      id,
      applyLocal: (hangout, userId, now) =>
          rules.leave(hangout, userId: userId, now: now),
      callRemote: (repository, hangoutId) => repository.leave(hangoutId),
    );
  }

  Future<void> cancel(String id) {
    return _mutateMembership(
      id,
      applyLocal: (hangout, userId, now) =>
          rules.cancel(hangout, userId: userId, now: now),
      callRemote: (repository, hangoutId) => repository.cancel(hangoutId),
    );
  }

  Future<void> end(String id) {
    return _mutateMembership(
      id,
      applyLocal: (hangout, userId, now) =>
          rules.end(hangout, userId: userId, now: now),
      callRemote: (repository, hangoutId) => repository.endHangout(hangoutId),
    );
  }

  Future<void> _mutateMembership(
    String id, {
    required Hangout Function(Hangout hangout, String userId, DateTime now)
    applyLocal,
    required Future<void> Function(
      HangoutRepository repository,
      String hangoutId,
    )
    callRemote,
  }) async {
    if (ref.read(pendingHangoutIdsProvider).contains(id)) {
      return;
    }

    final currentList = state.value;
    if (currentList == null) {
      return;
    }

    final index = currentList.indexWhere((h) => h.id == id);
    if (index == -1) {
      throw const HangoutNotFoundException();
    }

    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      throw const NotAuthenticatedException();
    }

    final previous = currentList[index];
    final now = ref.read(clockProvider)();
    final optimistic = applyLocal(previous, userId, now);

    state = AsyncData(_replaceById(currentList, optimistic));
    ref.read(pendingHangoutIdsProvider.notifier).add(id);

    final repository = ref.read(hangoutRepositoryProvider);
    try {
      await callRemote(repository, id);
      if (!ref.mounted) return;
      ref.read(pendingHangoutIdsProvider.notifier).remove(id);
      await silentRefresh();
    } catch (_) {
      if (ref.mounted) {
        final latestList = state.value;
        if (latestList != null) {
          state = AsyncData(_replaceById(latestList, previous));
        }
        ref.read(pendingHangoutIdsProvider.notifier).remove(id);
        unawaited(silentRefresh());
      }
      rethrow;
    }
  }

  List<Hangout> _replaceById(List<Hangout> list, Hangout updated) {
    return [
      for (final item in list)
        if (item.id == updated.id) updated else item,
    ];
  }
}

final hangoutsControllerProvider =
    AsyncNotifierProvider<HangoutsController, List<Hangout>>(
      HangoutsController.new,
      retry: (_, _) => null,
    );
