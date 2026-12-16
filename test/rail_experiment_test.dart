import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/rail_experiment.dart';

// The A/B arm has to be stable per customer, otherwise the two arms cannot
// be compared and one customer sees a different rail on every launch.
void main() {
  group('RailExperiment', () {
    test('the same user always lands in the same arm', () {
      const userId = 'uid_12345';

      expect(
        RailExperiment.bucketFor(userId),
        RailExperiment.bucketFor(userId),
      );
    });

    test('splits a realistic set of users roughly in half', () {
      var personalized = 0;

      for (var index = 0; index < 400; index++) {
        if (RailExperiment.bucketFor('user_$index') ==
            RailExperiment.personalized) {
          personalized++;
        }
      }

      expect(personalized, greaterThan(140));
      expect(personalized, lessThan(260));
    });

    test('a missing user always gets the personalized rail', () {
      expect(RailExperiment.bucketFor(null), RailExperiment.personalized);
      expect(RailExperiment.bucketFor(''), RailExperiment.personalized);
    });

    test('the bucket stays inside the number of buckets', () {
      for (final value in <String>['a', 'b', 'user_1', 'x' * 40]) {
        final bucket = RailExperiment.stableBucket(value, buckets: 5);

        expect(bucket, greaterThanOrEqualTo(0));
        expect(bucket, lessThan(5));
      }
    });
  });
}
