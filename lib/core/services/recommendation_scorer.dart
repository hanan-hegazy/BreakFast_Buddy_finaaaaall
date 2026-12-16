/// The ranking behind the personalized "You Might Love" rail.
///
/// This file is plain Dart: no Flutter, no Firebase. The service that
/// reads Firestore fills in the inputs, and this scorer turns them into a
/// ranked list with a reason for every pick. Keeping it pure makes the
/// ranking unit testable without a database.
library;

/// One product that can be recommended.
class RecommendationCandidate {
  final String id;
  final String subCategory;
  final String categoryId;

  const RecommendationCandidate({
    required this.id,
    required this.subCategory,
    required this.categoryId,
  });
}

/// Everything the scorer needs to rank the candidates.
class RecommendationInputs {
  final List<RecommendationCandidate> candidates;

  /// What is in the cart right now. Those products are never recommended.
  final Set<String> cartIds;

  /// The products this customer saved as favorites.
  final Set<String> favoriteIds;

  /// How many delivered orders of this customer contain each product.
  final Map<String, int> ownOrderCounts;

  /// When this customer last ordered each product (their own orders).
  final Map<String, DateTime?> lastOrderedAt;

  /// How many days of the weekly plan contain each product.
  final Map<String, int> plannerCounts;

  /// P(also ordered | in the cart) for every product, from all orders.
  final Map<String, double> coOccurrence;

  /// How many orders in the popularity window contain each product.
  final Map<String, int> popularityCounts;

  /// Sub categories the customer picked while the app had no data on them.
  final Set<String> preferredSubCategories;

  final DateTime now;
  final int limit;
  final int maxPerSubCategory;

  /// True for the control arm of the A/B test: rank by popularity only, so
  /// the personalized rail can be compared against plain popularity.
  final bool forcePopularity;

  const RecommendationInputs({
    required this.candidates,
    required this.cartIds,
    required this.favoriteIds,
    required this.ownOrderCounts,
    required this.lastOrderedAt,
    required this.plannerCounts,
    required this.coOccurrence,
    required this.popularityCounts,
    required this.preferredSubCategories,
    required this.now,
    this.limit = 6,
    this.maxPerSubCategory = 2,
    this.forcePopularity = false,
  });
}

/// One ranked product.
class ScoredCandidate {
  final String id;
  final double score;

  /// A short explanation shown to the customer, for example
  /// "Goes with what is in your cart".
  final String reason;

  const ScoredCandidate({
    required this.id,
    required this.score,
    required this.reason,
  });
}

class RecommendationScoreResult {
  final List<ScoredCandidate> items;

  /// True when nothing is known about this customer yet (no orders, no
  /// favorites, no plan, empty cart), so the list is built from
  /// popularity plus the preferences they picked.
  final bool isColdStart;

  const RecommendationScoreResult({
    required this.items,
    required this.isColdStart,
  });
}

class RecommendationScorer {
  const RecommendationScorer();

  /// The weights agreed in the plan. They add up to 1.0.
  static const double ownOrdersWeight = 0.40;
  static const double coOccurrenceWeight = 0.25;
  static const double favoritesWeight = 0.15;
  static const double plannerWeight = 0.10;
  static const double popularityWeight = 0.10;

  /// Products the customer ordered in the last day are still shown, but
  /// pushed down: today they may want something different.
  static const Duration recentlyOrderedWindow = Duration(hours: 24);
  static const double recentlyOrderedPenalty = 0.5;

  RecommendationScoreResult score(RecommendationInputs inputs) {
    final candidates = inputs.candidates
        .where((candidate) => !inputs.cartIds.contains(candidate.id))
        .toList();

    if (candidates.isEmpty) {
      return const RecommendationScoreResult(
        items: <ScoredCandidate>[],
        isColdStart: false,
      );
    }

    final isColdStart = inputs.ownOrderCounts.isEmpty &&
        inputs.favoriteIds.isEmpty &&
        inputs.plannerCounts.isEmpty &&
        inputs.cartIds.isEmpty;

    final popularityOnly = isColdStart || inputs.forcePopularity;

    final ownMax = _maxValue(
      candidates.map((c) => (inputs.ownOrderCounts[c.id] ?? 0).toDouble()),
    );
    final coOccurrenceMax = _maxValue(
      candidates.map((c) => inputs.coOccurrence[c.id] ?? 0),
    );
    final plannerMax = _maxValue(
      candidates.map((c) => (inputs.plannerCounts[c.id] ?? 0).toDouble()),
    );
    final popularityMax = _maxValue(
      candidates.map((c) => (inputs.popularityCounts[c.id] ?? 0).toDouble()),
    );

    final scored = <ScoredCandidate>[];

    for (final candidate in candidates) {
      final own = _normalise(
        (inputs.ownOrderCounts[candidate.id] ?? 0).toDouble(),
        ownMax,
      );
      final coOccurrence = _normalise(
        inputs.coOccurrence[candidate.id] ?? 0,
        coOccurrenceMax,
      );
      final favorite = inputs.favoriteIds.contains(candidate.id) ? 1.0 : 0.0;
      final planner = _normalise(
        (inputs.plannerCounts[candidate.id] ?? 0).toDouble(),
        plannerMax,
      );
      final popularity = _normalise(
        (inputs.popularityCounts[candidate.id] ?? 0).toDouble(),
        popularityMax,
      );
      final preferred = inputs.preferredSubCategories.contains(
        candidate.subCategory,
      )
          ? 1.0
          : 0.0;

      var score = ownOrdersWeight * own +
          coOccurrenceWeight * coOccurrence +
          favoritesWeight * favorite +
          plannerWeight * planner +
          popularityWeight * popularity;

      if (popularityOnly) {
        // Either nothing is known about this customer yet, or they are in
        // the control arm: what is popular leads, and the kinds they
        // picked come first.
        score = 0.5 * preferred + 0.5 * popularity;
      }

      final lastOrdered = inputs.lastOrderedAt[candidate.id];

      if (lastOrdered != null) {
        final since = inputs.now.difference(lastOrdered);

        if (!since.isNegative && since < recentlyOrderedWindow) {
          score = score * recentlyOrderedPenalty;
        }
      }

      scored.add(
        ScoredCandidate(
          id: candidate.id,
          score: score,
          reason: _reasonFor(
            isColdStart: popularityOnly,
            own: own,
            coOccurrence: coOccurrence,
            favorite: favorite,
            planner: planner,
            popularity: popularity,
            preferred: preferred,
          ),
        ),
      );
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;

      final byPopularity = (inputs.popularityCounts[b.id] ?? 0)
          .compareTo(inputs.popularityCounts[a.id] ?? 0);
      if (byPopularity != 0) return byPopularity;

      return a.id.compareTo(b.id);
    });

    final groups = <String, String>{
      for (final candidate in candidates) candidate.id: _groupOf(candidate),
    };

    final picked = <ScoredCandidate>[];
    final pickedIds = <String>{};
    final perGroup = <String, int>{};

    void fill(int maxPerGroup) {
      for (final candidate in scored) {
        if (picked.length >= inputs.limit) return;
        if (pickedIds.contains(candidate.id)) continue;

        final group = groups[candidate.id] ?? candidate.id;
        final used = perGroup[group] ?? 0;

        if (used >= maxPerGroup) continue;

        perGroup[group] = used + 1;
        pickedIds.add(candidate.id);
        picked.add(candidate);
      }
    }

    // A brand new customer gets variety first (one per sub category),
    // then the rest of the slots are filled the normal way.
    fill(isColdStart ? 1 : inputs.maxPerSubCategory);

    if (picked.length < inputs.limit) {
      fill(inputs.maxPerSubCategory);
    }

    return RecommendationScoreResult(items: picked, isColdStart: isColdStart);
  }

  static String _groupOf(RecommendationCandidate candidate) {
    final subCategory = candidate.subCategory.trim().toLowerCase();

    if (subCategory.isNotEmpty) return 'sub:$subCategory';

    return 'category:${candidate.categoryId}';
  }

  static double _maxValue(Iterable<double> values) {
    var max = 0.0;

    for (final value in values) {
      if (value > max) max = value;
    }

    return max;
  }

  static double _normalise(double value, double max) {
    if (max <= 0) return 0.0;

    final ratio = value / max;

    if (ratio < 0) return 0.0;
    if (ratio > 1) return 1.0;

    return ratio;
  }

  static String _reasonFor({
    required bool isColdStart,
    required double own,
    required double coOccurrence,
    required double favorite,
    required double planner,
    required double popularity,
    required double preferred,
  }) {
    if (isColdStart) {
      return preferred > 0 ? 'One of the kinds you picked' : 'Popular today';
    }

    var reason = 'Popular today';
    var best = 0.0;

    final parts = <String, double>{
      'You order it often': ownOrdersWeight * own,
      'Goes with what is in your cart': coOccurrenceWeight * coOccurrence,
      'Saved in your favorites': favoritesWeight * favorite,
      'From your weekly plan': plannerWeight * planner,
      'Popular today': popularityWeight * popularity,
    };

    parts.forEach((label, value) {
      if (value > best) {
        best = value;
        reason = label;
      }
    });

    return reason;
  }
}
