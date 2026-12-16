import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Demo breakfast orders, similar to what the app reads from Firestore.
  final transactions = <Set<String>>[
    {'Foul Sandwich', 'Tea'},
    {'Foul Sandwich', 'Tea'},
    {'Foul Sandwich', 'Tea', 'Feta Cheese'},
    {'Foul Sandwich', 'Feta Cheese'},
    {'Croissant', 'Coffee'},
    {'Croissant', 'Coffee'},
    {'Croissant', 'Coffee'},
    {'Pancakes', 'Honey'},
    {'Foul Sandwich', 'Tea'},
    {'Croissant', 'Coffee'},
  ];

  group('Apriori', () {
    test('finds the strong breakfast rules', () {
      const apriori = Apriori(minSupport: 0.2, minConfidence: 0.5);

      final rules = apriori.run(transactions);

      // Foul Sandwich -> Tea: 4 of the 5 foul orders have tea (0.8).
      final foulTea = rules.firstWhere(
        (rule) =>
            rule.antecedent.contains('Foul Sandwich') &&
            rule.consequent.contains('Tea'),
      );

      expect(foulTea.confidence, closeTo(0.8, 0.001));
      expect(foulTea.support, closeTo(0.4, 0.001));
      expect(foulTea.lift, greaterThan(1.0));

      // Croissant -> Coffee: all 4 croissant orders have coffee (1.0).
      final croissantCoffee = rules.firstWhere(
        (rule) =>
            rule.antecedent.contains('Croissant') &&
            rule.consequent.contains('Coffee'),
      );

      expect(croissantCoffee.confidence, closeTo(1.0, 0.001));
    });

    test('rules are sorted by confidence, strongest first', () {
      const apriori = Apriori(minSupport: 0.2, minConfidence: 0.5);

      final rules = apriori.run(transactions);

      for (var i = 0; i + 1 < rules.length; i++) {
        expect(
          rules[i].confidence,
          greaterThanOrEqualTo(rules[i + 1].confidence),
        );
      }
    });

    test('drops rules below the minimum confidence', () {
      const apriori = Apriori(minSupport: 0.1, minConfidence: 0.9);

      final rules = apriori.run(transactions);

      // Foul Sandwich -> Tea has confidence 0.8, so it must be gone.
      final foulTea = rules.where((rule) {
        return rule.antecedent.contains('Foul Sandwich') &&
            rule.consequent.contains('Tea');
      });

      expect(foulTea, isEmpty);
    });

    test('drops items below the minimum support', () {
      const apriori = Apriori(minSupport: 0.5, minConfidence: 0.0);

      final rules = apriori.run(transactions);

      // Pancakes and Honey appear once out of ten orders (0.1), so no
      // rule may mention them.
      for (final rule in rules) {
        expect(rule.antecedent.contains('Pancakes'), isFalse);
        expect(rule.consequent.contains('Honey'), isFalse);
      }
    });

    test('handles empty input safely', () {
      const apriori = Apriori();

      expect(apriori.run([]), isEmpty);
      expect(apriori.run([<String>{}]), isEmpty);
      expect(apriori.run([{'Tea'}]), isEmpty);
    });

    test('recommendFor suggests what goes with the current items', () {
      const apriori = Apriori(minSupport: 0.2, minConfidence: 0.5);

      final suggestions = apriori.recommendFor(
        transactions,
        {'Foul Sandwich'},
      );

      expect(suggestions, contains('Tea'));
      expect(suggestions, isNot(contains('Foul Sandwich')));
    });

    test('recommendFor returns nothing for unknown or empty items', () {
      const apriori = Apriori(minSupport: 0.2, minConfidence: 0.5);

      expect(apriori.recommendFor(transactions, {}), isEmpty);
      expect(apriori.recommendFor(transactions, {'Unknown Item'}), isEmpty);
    });
  });
}
