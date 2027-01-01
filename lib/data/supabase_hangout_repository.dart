import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/hangout.dart';
import '../models/new_hangout.dart';
import 'hangout_repository.dart';
import 'supabase_error_mapper.dart';

/// Supabase-backed implementation of [HangoutRepository].
class SupabaseHangoutRepository implements HangoutRepository {
  SupabaseHangoutRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Hangout>> fetchHangouts({required DateTime from}) async {
    try {
      final cutoff = from.toUtc().toIso8601String();
      final rows = await _client
          .from('hangouts')
          .select(
            'id,title,place,start_time,duration_minutes,status,ended_at,cancelled_at,max_people,creator_id,hangout_attendees(user_id,display_name,joined_at)',
          )
          .or('status.in.(upcoming,ongoing),start_time.gte.$cutoff')
          .order('start_time', ascending: true);

      return rows.map(_mapHangout).toList(growable: false);
    } catch (error) {
      throw mapSupabaseError(error);
    }
  }

  @override
  Future<void> create(NewHangout input) async {
    final payload = {
      'title': input.title.trim(),
      'place': input.place.trim(),
      'start_time': input.startTime.toUtc().toIso8601String(),
      'duration_minutes': input.durationMinutes,
      'max_people': input.maxPeople,
    };
    debugPrint('CREATE PAYLOAD: $payload');
    try {
      await _client.from('hangouts').insert(payload);
    } catch (e) {
      debugPrint('CREATE ERROR: ${e.runtimeType}: $e');
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<void> join(String hangoutId) async {
    try {
      await _client.rpc<void>(
        'join_hangout',
        params: {'p_hangout_id': hangoutId},
      );
    } catch (error) {
      throw mapSupabaseError(error);
    }
  }

  @override
  Future<void> leave(String hangoutId) async {
    try {
      await _client.rpc<void>(
        'leave_hangout',
        params: {'p_hangout_id': hangoutId},
      );
    } catch (error) {
      throw mapSupabaseError(error);
    }
  }

  @override
  Future<void> cancel(String hangoutId) async {
    try {
      await _client.rpc<void>(
        'cancel_hangout',
        params: {'p_hangout_id': hangoutId},
      );
    } catch (error) {
      throw mapSupabaseError(error);
    }
  }

  @override
  Future<void> endHangout(String hangoutId) async {
    try {
      await _client.rpc<void>(
        'end_hangout',
        params: {'p_hangout_id': hangoutId},
      );
    } catch (error) {
      throw mapSupabaseError(error);
    }
  }

  @override
  Stream<void> changes() {
    late final StreamController<void> controller;
    RealtimeChannel? channel;

    controller = StreamController<void>.broadcast(
      onListen: () {
        final createdChannel = _client.channel('public:hangouts_feed');
        createdChannel
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'hangouts',
            callback: (_) {
              if (!controller.isClosed) {
                controller.add(null);
              }
            },
          )
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'hangout_attendees',
            callback: (_) {
              if (!controller.isClosed) {
                controller.add(null);
              }
            },
          )
          ..subscribe();
        channel = createdChannel;
      },
      onCancel: () async {
        final active = channel;
        channel = null;
        if (active != null) {
          await _client.removeChannel(active);
        }
        await controller.close();
      },
    );

    return controller.stream;
  }

  Hangout _mapHangout(Map<String, dynamic> row) {
    final startTime = DateTime.parse(row['start_time'] as String).toLocal();
    final endedRaw = row['ended_at'] as String?;
    final cancelledRaw = row['cancelled_at'] as String?;
    final statusRaw = row['status'] as String?;
    final attendeesRaw = row['hangout_attendees'] as List<dynamic>? ?? const [];
    final attendees = attendeesRaw.whereType<Map<String, dynamic>>().map((
      attendee,
    ) {
      final joinedRaw = attendee['joined_at'] as String?;
      return Attendee(
        userId: attendee['user_id'] as String,
        displayName: (attendee['display_name'] as String?) ?? 'Guest',
        joinedAt: joinedRaw == null
            ? startTime
            : DateTime.parse(joinedRaw).toLocal(),
      );
    }).toList()..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));

    return Hangout(
      id: row['id'] as String,
      title: row['title'] as String,
      place: row['place'] as String,
      startTime: startTime,
      durationMinutes: (row['duration_minutes'] as num?)?.toInt() ?? 60,
      status: statusRaw == null
          ? HangoutStatus.upcoming
          : HangoutStatus.fromDb(statusRaw),
      endedAt: endedRaw == null ? null : DateTime.parse(endedRaw).toLocal(),
      cancelledAt: cancelledRaw == null
          ? null
          : DateTime.parse(cancelledRaw).toLocal(),
      maxPeople: (row['max_people'] as num).toInt(),
      creatorId: row['creator_id'] as String,
      attendees: attendees,
    );
  }
}
