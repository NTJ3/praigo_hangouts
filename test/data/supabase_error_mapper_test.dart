import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/data/supabase_error_mapper.dart';
import 'package:praigo_hangouts/domain/hangout_exceptions.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('mapSupabaseError', () {
    test('maps every documented PostgrestException error code', () {
      final cases = <String, Type>{
        'hangout_full': HangoutFullException,
        'already_joined': AlreadyJoinedException,
        'not_joined': NotJoinedException,
        'already_started': HangoutStartedException,
        'hangout_cancelled': HangoutCancelledException,
        'not_host': NotHostException,
        'already_cancelled': AlreadyCancelledException,
        'invalid_status_transition': InvalidStatusTransitionException,
        'not_ongoing': HangoutNotOngoingException,
        'creator_cannot_leave': CreatorCannotLeaveException,
        'not_found': HangoutNotFoundException,
        'not_authenticated': NotAuthenticatedException,
        'start_time_in_past': StartTimeInPastException,
        'start_time_too_far': StartTimeTooFarException,
      };

      for (final entry in cases.entries) {
        final mapped = mapSupabaseError(PostgrestException(message: entry.key));
        expect(
          mapped.runtimeType,
          entry.value,
          reason: 'Expected ${entry.key} to map to ${entry.value}',
        );
      }
    });

    test(
      'maps unknown PostgrestException message to UnknownHangoutException',
      () {
        final mapped = mapSupabaseError(
          const PostgrestException(message: 'unexpected_db_error'),
        );
        expect(mapped, isA<UnknownHangoutException>());
      },
    );

    test('maps socket and timeout errors to NetworkException', () {
      expect(
        mapSupabaseError(const SocketException('Failed host lookup')),
        isA<NetworkException>(),
      );
      expect(
        mapSupabaseError(TimeoutException('Timed out')),
        isA<NetworkException>(),
      );
      expect(
        mapSupabaseError(AuthRetryableFetchException(message: 'offline')),
        isA<NetworkException>(),
      );
    });

    test('maps arbitrary unknown errors to UnknownHangoutException', () {
      expect(
        mapSupabaseError(StateError('boom')),
        isA<UnknownHangoutException>(),
      );
    });
  });
}
