import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:breakfast_buddy/core/services/recommendation_service.dart';

void main() {
  const names = <String, String>{
    'a': 'Croissant',
    'b': 'Coffee',
    'c': 'Juice',
  };

  AssociationRule rule(
    Set<String> from,
    Set<String> to,
    double confidence,
    double lift,
  ) {
    return AssociationRule(
      antecedent: from,
      consequent: to,
      support: 0.3,
      confidence: confidence,
      lift: lift,
    );
  }

  group('combosFromRules', () {
    test('uses only one-to-one rules', () {
      final combos = RecommendationService.combosFromRules(<AssociationRule>[
        rule({'a', 'b'}, {'c'}, 0.9, 2.0),
        rule({'a'}, {'b', 'c'}, 0.8, 2.0),
        rule({'a'}, {'b'}, 0.7, 2.0),
      ], names);

      expect(combos.length, 1);
      expect(combos.first.firstProductId, 'a');
      expect(combos.first.secondProductId, 'b');
      expect(combos.first.confidence, 0.7);
    });

    test('drops pairs that are not really linked (lift 1 or less)', () {
      final combos = RecommendationService.combosFromRules(<AssociationRule>[
        rule({'a'}, {'b'}, 0.9, 0.8),
        rule({'a'}, {'c'}, 0.6, 1.0),
        rule({'b'}, {'c'}, 0.5, 1.5),
      ], names);

      expect(combos.length, 1);
      expect(combos.first.secondProductId, 'c');
    });

    test('lists a pair once, keeping the stronger direction', () {
      final combos = RecommendationService.combosFromRules(<AssociationRule>[
        rule({'a'}, {'b'}, 1.0, 2.5),
        rule({'b'}, {'a'}, 0.6, 2.5),
      ], names);

      expect(combos.length, 1);
      expect(combos.first.firstName, 'Croissant');
      expect(combos.first.confidence, 1.0);
    });
  });
}
