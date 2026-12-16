import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/rating_totals.dart';

// products.ratingAvg / ratingCount are moved by these numbers, so a customer
// changing their mind must not count as two votes.
void main() {
  group('RatingTotals', () {
    test('a first rating starts the average', () {
      final next = RatingTotals.apply(current: RatingTotals.empty, stars: 4);

      expect(next.count, 1);
      expect(next.average, closeTo(4.0, 0.001));
    });

    test('a second rating moves the average', () {
      final first = RatingTotals.apply(current: RatingTotals.empty, stars: 5);
      final second = RatingTotals.apply(current: first, stars: 3);

      expect(second.count, 2);
      expect(second.average, closeTo(4.0, 0.001));
    });

    test('changing a rating replaces it instead of adding a vote', () {
      final first = RatingTotals.apply(current: RatingTotals.empty, stars: 2);
      final changed = RatingTotals.apply(
        current: first,
        stars: 5,
        previousStars: 2,
      );

      expect(changed.count, 1);
      expect(changed.average, closeTo(5.0, 0.001));
    });

    test('stars outside 1 to 5 are clamped', () {
      expect(
        RatingTotals.apply(current: RatingTotals.empty, stars: 9).average,
        closeTo(5.0, 0.001),
      );
      expect(
        RatingTotals.apply(current: RatingTotals.empty, stars: 0).average,
        closeTo(1.0, 0.001),
      );
    });

    test('an empty total has no average', () {
      expect(RatingTotals.empty.average, 0);
    });
  });
}
