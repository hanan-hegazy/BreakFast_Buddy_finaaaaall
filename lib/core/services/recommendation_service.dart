import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:breakfast_buddy/core/services/order_training_data.dart';
import 'package:breakfast_buddy/models/product_model.dart';

// Builds the smart meal combos from the orders stored in Firestore, using
// the Apriori algorithm.
//
// The idea in short:
// 1. Read the recent orders (only successful ones; demo orders are used
//    only when there are no real orders).
// 2. Turn every order into a set of product ids.
// 3. Run Apriori on those sets to find rules like
//    "customers who order X usually also order Y".
// 4. Use the rules for the combos screen and for suggestions.
//
// The training data itself is built by OrderTrainingData, so the combos
// screen and the personalized rail in the home screen learn from exactly
// the same orders.
/// A two-item combo mined from orders, carrying both product ids (so renamed
/// products still match the live catalog) and historical fallback names.
class ComboSuggestion {
  final String firstProductId;
  final String secondProductId;
  final String firstName;
  final String secondName;
  final double support;
  final double confidence;
  final double lift;

  const ComboSuggestion({
    required this.firstProductId,
    required this.secondProductId,
    required this.firstName,
    required this.secondName,
    required this.support,
    required this.confidence,
    required this.lift,
  });
}

class RecommendationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final OrderTrainingDataLoader _trainingLoader =
      OrderTrainingDataLoader.instance;

  // Support and confidence thresholds. With few orders these low values
  // still produce visible rules; they can be raised as the restaurant
  // collects more orders.
  static const double _minSupport = 0.05;
  static const double _minConfidence = 0.2;

  // A combo needs the pair to be seen in at least two orders.
  static const Apriori _apriori = Apriori(
    minSupport: _minSupport,
    minConfidence: _minConfidence,
    minCount: 2,
  );

  Future<OrderTrainingData> _training() => _trainingLoader.load();

  // All association rules found in the orders, strongest first.
  //
  // The rules are returned with product names because legacy callers expect
  // display names; the rules themselves are computed on product ids so a
  // renamed product does not split into two items.
  Future<List<AssociationRule>> getRules() async {
    final training = await _training();
    final rules = _apriori.run(training.transactions);

    return <AssociationRule>[
      for (final rule in rules)
        AssociationRule(
          antecedent: _namesOf(rule.antecedent, training.productNames),
          consequent: _namesOf(rule.consequent, training.productNames),
          support: rule.support,
          confidence: rule.confidence,
          lift: rule.lift,
        ),
    ];
  }

  /// Combo pairs with product ids preserved so screens can match renamed
  /// products reliably against the live catalog.
  Future<List<ComboSuggestion>> getComboSuggestions() async {
    final training = await _training();
    final rules = _apriori.run(training.transactions);

    return combosFromRules(rules, training.productNames);
  }

  /// Turns Apriori rules into two-item combos.
  ///
  /// Only rules with exactly one product on each side are used: a rule such
  /// as {A, B} -> C is about three products, so showing it as "A + C" would
  /// claim a confidence it does not have. Rules whose lift is not above 1 are
  /// dropped (the pair is not really linked), and when both A -> B and B -> A
  /// exist only the stronger direction is kept, so a pair is listed once.
  /// The rules arrive strongest first and that order is kept.
  static List<ComboSuggestion> combosFromRules(
    List<AssociationRule> rules,
    Map<String, String> productNames,
  ) {
    final seenPairs = <String>{};
    final combos = <ComboSuggestion>[];

    for (final rule in rules) {
      if (rule.antecedent.length != 1 || rule.consequent.length != 1) continue;
      if (rule.lift <= 1) continue;

      final first = rule.antecedent.first;
      final second = rule.consequent.first;
      final pairKey = (<String>[first, second]..sort()).join('\u0001');

      if (!seenPairs.add(pairKey)) continue;

      combos.add(
        ComboSuggestion(
          firstProductId: first,
          secondProductId: second,
          firstName: productNames[first] ?? first,
          secondName: productNames[second] ?? second,
          support: rule.support,
          confidence: rule.confidence,
          lift: rule.lift,
        ),
      );
    }

    return combos;
  }

  Set<String> _namesOf(Set<String> ids, Map<String, String> productNames) {
    return ids.map((id) => productNames[id] ?? id).toSet();
  }

  // Suggestions based on what the customer has right now, for example
  // the products already in the cart. Takes product ids, returns ids.
  Future<List<String>> getSuggestionsFor(
    Set<String> currentProductIds, {
    int limit = 10,
  }) async {
    if (currentProductIds.isEmpty) return [];

    final training = await _training();

    return _apriori.recommendFor(
      training.transactions,
      currentProductIds,
      limit: limit,
    );
  }

  // The suggested products themselves, resolved from the ids Apriori
  // recommends for the given items (a cart, a favorite list, or the
  // product the customer is looking at).
  Future<List<ProductModel>> getSuggestedProducts(
    Set<String> currentProductIds, {
    int limit = 10,
  }) async {
    final ids = await getSuggestionsFor(currentProductIds, limit: limit);

    if (ids.isEmpty) return [];

    final snapshot = await _firestore.collection('products').get();

    final productsById = <String, ProductModel>{};

    for (final doc in snapshot.docs) {
      final product = ProductModel.fromMap(doc.id, doc.data());

      if (product.isAvailable) {
        productsById[product.id] = product;
      }
    }

    return ids
        .map((id) => productsById[id])
        .whereType<ProductModel>()
        .take(limit)
        .toList();
  }

  // How many orders were used to build the rules. Shown on the combos
  // screen so it is clear the suggestions come from real orders.
  Future<int> getOrderCountUsed() async {
    final training = await _training();

    return training.orderCount;
  }
}
