import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:breakfast_buddy/core/services/recommendation_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = <Set<String>>[
    {'croissant', 'coffee', 'pancakes'},
    {'croissant', 'coffee'},
    {'pancakes', 'juice'},
    {'croissant', 'coffee', 'juice'},
  ];
  const apriori = Apriori(minSupport: 0.5, minConfidence: 0.5);
  final rules = apriori.run(data);
  Picks pick(Set<String> bought, {Set<String>? available, List<AssociationRule>? r}) =>
      pickRecommendations(
        rules: r ?? rules,
        popular: ['coffee', 'juice'],
        purchased: bought,
        cart: {},
        available: available ?? {'croissant', 'coffee', 'juice'},
      );

  test('frequent itemsets, low support and pruning', () {
    final found = apriori.frequentItemsets(data);
    expect(found.length, equals(5));
    expect(found.values, contains(3));
    expect(found.keys.where((k) => k.split('\u0001').length == 3), isEmpty);
  });

  test('support, confidence and lift', () {
    final r = rules.firstWhere((r) => r.antecedent.contains('croissant'));
    expect(r.support, closeTo(0.75, 0.001));
    expect(r.confidence, closeTo(1, 0.001));
    expect(r.lift, closeTo(1.333, 0.001));
  });

  test('empty data and duplicate products', () {
    expect(apriori.run([]), isEmpty);
    final found = apriori.frequentItemsets([
      <String>{...['tea', 'tea']},
    ]);
    expect(found.values.first, equals(1));
  });

  test('history gives rule picks, without owned products', () {
    final p = pick({'croissant'});
    expect(p.fromRules, isTrue);
    expect(p.ids, equals(['coffee']));
  });

  test('new customer and no rules fall back to popular', () {
    expect(pick({}).fromRules, isFalse);
    expect(pick({'croissant'}, r: []).fromRules, isFalse);
  });

  test('unavailable products are excluded', () {
    expect(pick({'croissant'}, available: {'juice'}).ids, equals(['juice']));
  });

  test('which orders count', () {
    expect(isSuccessfulOrder({'status': 'delivered'}), isTrue);
    expect(isSuccessfulOrder({'status': 'cancelled', 'paymentStatus': 'paid'}), isFalse);
    expect(isSuccessfulOrder({'status': 'pending', 'paymentStatus': 'pending'}), isFalse);
    expect(isSuccessfulOrder({'status': 'delivered', 'paymentMethod': 'Card'}), isFalse);
  });

  test('rates are null without events', () {
    expect(evaluate([], [])['clickThroughRate'], equals(null));
  });
}
