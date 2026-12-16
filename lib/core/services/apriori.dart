/// Pure Dart implementation of the Apriori association-rule algorithm.
///
/// It takes a list of transactions (each transaction is the set of product
/// names in one order) and finds rules of the shape:
///
///   {croissant} -> {coffee}
///
/// meaning "customers who ordered a croissant usually also order coffee".
///
/// For every rule it computes:
/// - support: how often the items appear together out of all orders.
/// - confidence: out of the orders that contain the antecedent, how many
///   also contain the consequent.
/// - lift: how much more likely the consequent is with the antecedent
///   compared to random. A lift above 1 means the pair is really linked.
///
/// This file has no Flutter or Firebase imports so it can be unit tested
/// and reused anywhere.
library;

class AssociationRule {
  final Set<String> antecedent;
  final Set<String> consequent;
  final double support;
  final double confidence;
  final double lift;

  const AssociationRule({
    required this.antecedent,
    required this.consequent,
    required this.support,
    required this.confidence,
    required this.lift,
  });

  @override
  String toString() {
    return '${antecedent.join(' + ')} -> ${consequent.join(' + ')} '
        '(support: ${support.toStringAsFixed(2)}, '
        'confidence: ${confidence.toStringAsFixed(2)}, '
        'lift: ${lift.toStringAsFixed(2)})';
  }
}

class Apriori {
  final double minSupport;
  final double minConfidence;

  /// An itemset seen fewer times than this is treated as noise.
  final int minCount;
  final double minLift;

  const Apriori({
    this.minSupport = 0.05,
    this.minConfidence = 0.3,
    this.minCount = 1,
    this.minLift = 0,
  });

  static String _key(Iterable<String> items) =>
      (items.toList()..sort()).join('\u0001');

  /// Level by level search: returns every frequent itemset with its count.
  Map<String, int> frequentItemsets(List<Set<String>> transactions) {
    final total = transactions.where((t) => t.isNotEmpty).length;
    final frequent = <String, int>{};

    // Level 1 candidates: every single item.
    var candidates = <Set<String>>[
      for (final item in {for (final t in transactions) ...t}) {item},
    ];

    while (candidates.isNotEmpty) {
      // Count each candidate and keep the frequent ones.
      final level = <Set<String>>[];
      for (final candidate in candidates) {
        final count =
            transactions.where((t) => t.containsAll(candidate)).length;
        if (count >= minCount && count / total >= minSupport) {
          level.add(candidate);
          frequent[_key(candidate)] = count;
        }
      }

      // Join step: two k-itemsets that differ by one item make a k+1 one.
      final next = <String, Set<String>>{};
      for (var i = 0; i < level.length; i++) {
        for (var j = i + 1; j < level.length; j++) {
          final union = level[i].union(level[j]);
          if (union.length != level[i].length + 1) continue;
          // Prune step (Apriori property): every subset must be frequent.
          final allFrequent = union.every(
            (item) => frequent.containsKey(_key(union.where((x) => x != item))),
          );
          if (allFrequent) next[_key(union)] = union;
        }
      }
      candidates = next.values.toList();
    }
    return frequent;
  }

  List<AssociationRule> run(List<Set<String>> transactions) {
    final clean = transactions.where((t) => t.isNotEmpty).toList();
    final total = clean.length;
    final frequent = frequentItemsets(clean);
    final rules = <AssociationRule>[];

    for (final entry in frequent.entries) {
      final items = entry.key.split('\u0001');
      // Each bit mask picks one non-empty proper subset as the antecedent.
      for (var mask = 1; mask < (1 << items.length) - 1; mask++) {
        final a = <String>{};
        final c = <String>{};
        for (var i = 0; i < items.length; i++) {
          (mask & (1 << i) != 0 ? a : c).add(items[i]);
        }
        final confidence = entry.value / frequent[_key(a)]!;
        final lift = confidence / (frequent[_key(c)]! / total);
        if (confidence < minConfidence || lift < minLift) continue;
        rules.add(AssociationRule(
          antecedent: a,
          consequent: c,
          support: entry.value / total,
          confidence: confidence,
          lift: lift,
        ));
      }
    }

    rules.sort((a, b) {
      final byConfidence = b.confidence.compareTo(a.confidence);
      if (byConfidence != 0) return byConfidence;
      return b.support.compareTo(a.support);
    });
    return rules;
  }

  /// Given what the customer already has (cart, favorites or past orders),
  /// returns the suggested product names ordered by confidence.
  List<String> recommendFor(
    List<Set<String>> transactions,
    Set<String> currentItems, {
    int limit = 10,
  }) {
    if (currentItems.isEmpty) return [];

    final rules = run(transactions);
    final suggestions = <String>[];

    for (final rule in rules) {
      final matches = rule.antecedent.every(currentItems.contains);
      final isNew = rule.consequent.every((item) {
        return !currentItems.contains(item);
      });

      if (matches && isNew) {
        for (final item in rule.consequent) {
          if (!suggestions.contains(item)) {
            suggestions.add(item);
          }
        }
      }

      if (suggestions.length >= limit) break;
    }

    return suggestions.take(limit).toList();
  }
}
