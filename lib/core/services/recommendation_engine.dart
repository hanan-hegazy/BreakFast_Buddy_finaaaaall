/// Pure Dart: picking recommendations from rules, and measuring them.
library;

import 'package:breakfast_buddy/core/services/apriori.dart';

/// Below this many successful orders no rules are trusted.
const int minTransactions = 5;

/// A completed purchase: not cancelled, and paid or delivered.
/// Card orders must be paid.
bool isSuccessfulOrder(Map<String, dynamic> order) {
  final status = order['status'];
  final payment = order['paymentStatus'];
  if (status == 'cancelled' || payment == 'failed' || payment == 'refunded') {
    return false;
  }
  if (order['paymentMethod'] == 'Card') return payment == 'paid';
  return status == 'delivered' || payment == 'paid';
}

class Picks {
  /// Product ids, best first.
  final List<String> ids;

  /// False means these are popular products, not personal ones.
  final bool fromRules;
  const Picks(this.ids, {required this.fromRules});
}

Picks pickRecommendations({
  required List<AssociationRule> rules,
  required List<String> popular,
  required Set<String> purchased,
  required Set<String> cart,
  required Set<String> available,
  int limit = 6,
}) {
  final known = {...purchased, ...cart};
  bool allowed(String id) => available.contains(id) && !known.contains(id);

  final matching = rules
      .where((r) => r.lift > 1 && known.containsAll(r.antecedent))
      .toList()
    ..sort((a, b) {
      final c = b.confidence.compareTo(a.confidence);
      return c != 0 ? c : b.lift.compareTo(a.lift);
    });
  final ids = <String>{
    for (final rule in matching) ...rule.consequent.where(allowed),
  };

  if (ids.isNotEmpty) return Picks(ids.take(limit).toList(), fromRules: true);
  return Picks(popular.where(allowed).take(limit).toList(), fromRules: false);
}

/// Click-through, add-to-cart and conversion rates. A rate is null when
/// there is nothing to measure yet. Conversion means: added to cart from a
/// recommendation, then successfully ordered within 7 days.
Map<String, num?> evaluate(
  List<Map<String, dynamic>> events,
  List<({String userId, Set<String> items, DateTime at})> orders,
) {
  var shown = 0, clicks = 0, adds = 0, bought = 0;
  final products = <String>{};

  for (final e in events) {
    if (e['event'] == 'impression') {
      final ids = (e['itemIds'] as List? ?? const []).cast<String>();
      shown += ids.length;
      products.addAll(ids);
    } else if (e['event'] == 'click') {
      clicks++;
    } else if (e['event'] == 'add_to_cart') {
      adds++;
      final at = e['at'] as DateTime?;
      if (at != null &&
          orders.any((o) =>
              o.userId == e['userId'] &&
              o.items.contains(e['itemId']) &&
              o.at.isAfter(at) &&
              o.at.difference(at).inDays < 7)) {
        bought++;
      }
    }
  }

  return {
    'productsRecommended': products.length,
    'clickThroughRate': shown == 0 ? null : clicks / shown,
    'addToCartRate': shown == 0 ? null : adds / shown,
    'conversionRate': adds == 0 ? null : bought / adds,
  };
}
