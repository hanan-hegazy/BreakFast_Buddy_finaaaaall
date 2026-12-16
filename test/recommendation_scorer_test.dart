import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/recommendation_scorer.dart';

// The ranking behind the "You Might Love" rail. These tests describe the
// behaviour agreed in the plan: the five weights, cart items never
// recommended, at most two products per sub category, items ordered in the
// last day pushed down, and popularity as the cold start.
void main() {
  final now = DateTime(2026, 12, 8, 9);

  RecommendationInputs inputs({
    List<RecommendationCandidate>? candidates,
    Set<String> cartIds = const <String>{},
    Set<String> favoriteIds = const <String>{},
    Map<String, int> ownOrderCounts = const <String, int>{},
    Map<String, DateTime?> lastOrderedAt = const <String, DateTime?>{},
    Map<String, int> plannerCounts = const <String, int>{},
    Map<String, double> coOccurrence = const <String, double>{},
    Map<String, int> popularityCounts = const <String, int>{},
    Set<String> preferred = const <String>{},
    int limit = 6,
    int maxPerSubCategory = 2,
  }) {
    return RecommendationInputs(
      candidates: candidates ??
          const <RecommendationCandidate>[
            RecommendationCandidate(
              id: 'coffee',
              subCategory: 'Hot Drinks',
              categoryId: 'cat_drinks',
            ),
            RecommendationCandidate(
              id: 'tea',
              subCategory: 'Hot Drinks',
              categoryId: 'cat_drinks',
            ),
            RecommendationCandidate(
              id: 'croissant',
              subCategory: 'Bakery',
              categoryId: 'cat_bakery',
            ),
          ],
      cartIds: cartIds,
      favoriteIds: favoriteIds,
      ownOrderCounts: ownOrderCounts,
      lastOrderedAt: lastOrderedAt,
      plannerCounts: plannerCounts,
      coOccurrence: coOccurrence,
      popularityCounts: popularityCounts,
      preferredSubCategories: preferred,
      now: now,
      limit: limit,
      maxPerSubCategory: maxPerSubCategory,
    );
  }

  const scorer = RecommendationScorer();

  group('RecommendationScorer', () {
    test('never recommends a product that is already in the cart', () {
      final result = scorer.score(
        inputs(
          cartIds: const <String>{'coffee'},
          ownOrderCounts: const <String, int>{'coffee': 4, 'tea': 1},
        ),
      );

      expect(
        result.items.map((item) => item.id),
        isNot(contains('coffee')),
      );
    });

    test('the weights rank a product the customer orders often first', () {
      final result = scorer.score(
        inputs(
          ownOrderCounts: const <String, int>{'coffee': 5, 'croissant': 1},
          popularityCounts: const <String, int>{
            'coffee': 2,
            'tea': 9,
            'croissant': 4,
          },
        ),
      );

      expect(result.items.first.id, 'coffee');
      expect(result.items.first.reason, 'You order it often');
    });

    test('a favorite beats popularity', () {
      final result = scorer.score(
        inputs(
          favoriteIds: const <String>{'croissant'},
          popularityCounts: const <String, int>{
            'coffee': 9,
            'tea': 8,
            'croissant': 1,
          },
        ),
      );

      expect(result.items.first.id, 'croissant');
      expect(result.items.first.reason, 'Saved in your favorites');
    });

    test('a product ordered in the last day is pushed down', () {
      final recent = scorer.score(
        inputs(
          ownOrderCounts: const <String, int>{'coffee': 3, 'tea': 3},
          lastOrderedAt: <String, DateTime?>{
            'coffee': now.subtract(const Duration(hours: 2)),
          },
          popularityCounts: const <String, int>{'coffee': 5, 'tea': 5},
        ),
      );

      expect(recent.items.first.id, 'tea');

      final old = scorer.score(
        inputs(
          ownOrderCounts: const <String, int>{'coffee': 3, 'tea': 3},
          lastOrderedAt: <String, DateTime?>{
            'coffee': now.subtract(const Duration(days: 3)),
          },
          popularityCounts: const <String, int>{'coffee': 5, 'tea': 5},
        ),
      );

      // Same signals, but no penalty: the tie is broken by popularity.
      expect(old.items.first.id, 'coffee');
    });

    test('at most two products per sub category', () {
      final result = scorer.score(
        inputs(
          candidates: const <RecommendationCandidate>[
            RecommendationCandidate(
              id: 'coffee',
              subCategory: 'Hot Drinks',
              categoryId: 'cat_drinks',
            ),
            RecommendationCandidate(
              id: 'tea',
              subCategory: 'Hot Drinks',
              categoryId: 'cat_drinks',
            ),
            RecommendationCandidate(
              id: 'juice',
              subCategory: 'Hot Drinks',
              categoryId: 'cat_drinks',
            ),
            RecommendationCandidate(
              id: 'croissant',
              subCategory: 'Bakery',
              categoryId: 'cat_bakery',
            ),
          ],
          ownOrderCounts: const <String, int>{
            'coffee': 5,
            'tea': 4,
            'juice': 3,
            'croissant': 1,
          },
        ),
      );

      final hotDrinks = result.items
          .where((item) => item.id != 'croissant')
          .toList();

      expect(hotDrinks.length, 2);
      expect(result.items.length, 3);
    });

    test('a new customer gets popular products, one per sub category first', () {
      final result = scorer.score(
        inputs(
          popularityCounts: const <String, int>{
            'coffee': 9,
            'tea': 8,
            'croissant': 2,
          },
        ),
      );

      expect(result.isColdStart, isTrue);

      // Variety first: the popular Hot Drinks pick, then the Bakery one,
      // and only then the second Hot Drinks to fill the rail.
      expect(result.items.map((item) => item.id).toList(), <String>[
        'coffee',
        'croissant',
        'tea',
      ]);
    });

    test('the kinds a new customer picks come first', () {
      final result = scorer.score(
        inputs(
          preferred: const <String>{'Bakery'},
          popularityCounts: const <String, int>{
            'coffee': 9,
            'tea': 8,
            'croissant': 1,
          },
        ),
      );

      expect(result.isColdStart, isTrue);
      expect(result.items.first.id, 'croissant');
      expect(result.items.first.reason, 'One of the kinds you picked');
    });

    test('what goes with the cart can carry a product', () {
      final result = scorer.score(
        inputs(
          cartIds: const <String>{'coffee'},
          coOccurrence: const <String, double>{'croissant': 0.9},
          // Tea is the most popular product, but it has no link to the
          // cart, so the co-occurrence signal should still win.
          popularityCounts: const <String, int>{'tea': 9},
        ),
      );

      expect(result.items.first.id, 'croissant');
      expect(
        result.items.first.reason,
        'Goes with what is in your cart',
      );
    });
  });
}
