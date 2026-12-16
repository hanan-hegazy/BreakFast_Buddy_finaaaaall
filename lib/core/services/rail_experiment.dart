/// A stable A/B bucket for the personalized rail.
///
/// Plain Dart so the bucket is deterministic and testable: the same
/// customer always lands in the same arm, on every device and every run.
library;

class RailExperiment {
  const RailExperiment._();

  /// Turn this off to give everybody the personalized rail.
  static const bool enabled = true;

  static const String personalized = 'personalized';
  static const String popularity = 'popularity';

  /// FNV-1a over the user id. String.hashCode is not guaranteed to stay the
  /// same between runs, which would move people between arms.
  static int stableBucket(String value, {int buckets = 2}) {
    if (buckets <= 1) return 0;

    var hash = 0x811c9dc5;

    for (final unit in value.codeUnits) {
      hash ^= unit & 0xFFFF;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }

    return hash % buckets;
  }

  /// Which arm this customer is in. No user, or the experiment turned off,
  /// means the personalized rail.
  static String bucketFor(String? userId) {
    if (!enabled || userId == null || userId.isEmpty) return personalized;

    return stableBucket(userId) == 0 ? personalized : popularity;
  }

  static bool isPersonalized(String bucket) => bucket == personalized;
}
