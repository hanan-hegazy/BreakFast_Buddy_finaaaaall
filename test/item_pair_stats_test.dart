import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/item_pair_stats.dart';

// The numbers behind the "goes well with" rows. They are computed once from
// the training transactions and read from a single document, so the maths
// has to be right before it is written.
void main() {
  final transactions = <Set<String>>[
    {'coffee', 'croissant'},
    {'coffee', 'croissant'},
    {'coffee', 'croissant'},
    {'coffee', 'tea'},
    {'coffee', 'tea'},
    {'foul', 'tea'},
  ];

  group('ItemPairStats', () {
    test('counts each pair in both directions', () {
      final stats = ItemPairStats.buildFromTransactions(transactions);

      expect(stats.orderCount, 6);

      final coffee = stats.forItem('coffee');

      expect(coffee.first.id, 'croissant');
      expect(coffee.first.count, 3);
      // 3 of the 5 coffee orders also had a croissant.
      expect(coffee.first.confidence, closeTo(0.6, 0.001));
      // croissant support is 3/6, so lift = 0.6 / 0.5.
      expect(coffee.first.lift, closeTo(1.2, 0.001));

      final croissant = stats.forItem('croissant');

      expect(croissant.first.id, 'coffee');
      // Every croissant order also had a coffee.
      expect(croissant.first.confidence, closeTo(1.0, 0.001));
    });

    test('drops a pair that appears in fewer orders than the minimum', () {
      final stats = ItemPairStats.buildFromTransactions(<Set<String>>[
        {'coffee', 'croissant'},
        {'coffee', 'tea'},
      ]);

      expect(stats.forItem('coffee'), isEmpty);
      expect(stats.isEmpty, isTrue);
    });

    test('suggestions skip what is already there and rank by confidence', () {
      final stats = ItemPairStats.buildFromTransactions(transactions);

      final suggestions = stats.suggestionsFor(<String>['coffee']);

      expect(
        suggestions.map((stat) => stat.id).toList(),
        <String>['croissant', 'tea'],
      );
    });

    test('a cart with two products merges both their partners', () {
      final stats = ItemPairStats.buildFromTransactions(transactions);

      final suggestions = stats.suggestionsFor(<String>['croissant', 'tea']);

      // Coffee is the partner of both, and the products in the cart are
      // never suggested back.
      expect(suggestions.first.id, 'coffee');
      expect(suggestions.map((stat) => stat.id), isNot(contains('tea')));
      expect(suggestions.map((stat) => stat.id), isNot(contains('croissant')));
    });

    test('survives a round trip through a map', () {
      final stats = ItemPairStats.buildFromTransactions(
        transactions,
        generatedAt: DateTime.utc(2026, 12, 8),
      );
      final restored = ItemPairStats.fromMap(stats.toMap());

      expect(restored.orderCount, stats.orderCount);
      expect(restored.minCount, stats.minCount);
      expect(restored.generatedAtMs, stats.generatedAtMs);
      expect(restored.forItem('coffee').first.id, 'croissant');
      expect(
        restored.forItem('coffee').first.confidence,
        closeTo(0.6, 0.001),
      );
    });

    test('an empty document reads back as empty', () {
      final restored = ItemPairStats.fromMap(const <String, dynamic>{});

      expect(restored.isEmpty, isTrue);
      expect(restored.orderCount, 0);
    });
  });
}
