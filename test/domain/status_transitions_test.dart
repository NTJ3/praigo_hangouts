import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/domain/status_transitions.dart';
import 'package:praigo_hangouts/models/hangout.dart';

void main() {
  group('HangoutStatus serialization', () {
    test('fromDb and toDb round-trip every status', () {
      for (final status in HangoutStatus.values) {
        expect(HangoutStatus.fromDb(status.toDb()), status);
      }
      expect(() => HangoutStatus.fromDb('unknown'), throwsArgumentError);
    });
  });

  group('canTransition', () {
    test(
      'every allowed transition returns true and every other returns false',
      () {
        const allowed = {
          (HangoutStatus.upcoming, HangoutStatus.ongoing),
          (HangoutStatus.upcoming, HangoutStatus.cancelled),
          (HangoutStatus.ongoing, HangoutStatus.completed),
          (HangoutStatus.ongoing, HangoutStatus.ended),
        };

        for (final from in HangoutStatus.values) {
          for (final to in HangoutStatus.values) {
            final expected = allowed.contains((from, to));
            expect(
              canTransition(from, to),
              expected,
              reason: 'canTransition($from, $to) should be $expected',
            );
          }
        }
      },
    );
  });
}
