/// The running total behind a product's ratingAvg / ratingCount.
///
/// Plain Dart so the arithmetic is testable: a customer changing their
/// rating must not count twice.
library;

class RatingTotals {
  final double sum;
  final int count;

  const RatingTotals({required this.sum, required this.count});

  static const RatingTotals empty = RatingTotals(sum: 0, count: 0);

  double get average => count <= 0 ? 0 : sum / count;

  /// Applies one rating. [previousStars] is what this customer gave before
  /// (null for a first rating), so an update replaces it instead of adding
  /// a second vote.
  static RatingTotals apply({
    required RatingTotals current,
    required int stars,
    int? previousStars,
  }) {
    final clamped = stars < 1 ? 1 : (stars > 5 ? 5 : stars);

    var sum = current.sum;
    var count = current.count;

    if (previousStars != null) {
      sum -= previousStars;
      count -= 1;

      if (sum < 0) sum = 0;
      if (count < 0) count = 0;
    }

    return RatingTotals(sum: sum + clamped, count: count + 1);
  }
}
