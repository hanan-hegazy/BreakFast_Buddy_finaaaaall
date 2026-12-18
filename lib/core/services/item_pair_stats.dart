/// Item to item statistics behind the "goes well with" rows.
///
/// Plain Dart on purpose. The admin rebuild builds this once from the
/// training transactions and writes it as a single document, and every
/// client reads that document instead of reading the orders collection.
library;

class ItemPairStat {
  /// The other product.
  final String id;

  /// How many orders contain both products.
  final int count;

  /// P(this product is also in the order | the product we started from is).
  final double confidence;

  /// How much more likely that is than random. Above 1 means linked.
  final double lift;

  const ItemPairStat({
    required this.id,
    required this.count,
    required this.confidence,
    required this.lift,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'count': count,
      'confidence': confidence,
      'lift': lift,
    };
  }

  factory ItemPairStat.fromMap(Map<String, dynamic> data) {
    return ItemPairStat(
      id: (data['id'] ?? '').toString(),
      count: (data['count'] as num?)?.toInt() ?? 0,
      confidence: (data['confidence'] as num?)?.toDouble() ?? 0,
      lift: (data['lift'] as num?)?.toDouble() ?? 0,
    );
  }
}

class ItemPairStats {
  /// Pairs seen in fewer orders than this are noise, not a pattern.
  static const int defaultMinCount = 2;

  /// How many partners are kept per product.
  static const int maxPerItem = 8;

  /// A partner is kept only when it is bought with the product more often
  /// than it is bought at all (lift above 1). Without this, a product that
  /// sits in almost every order would be suggested next to everything, which
  /// is popularity and not a real association.
  static const double minLift = 1.0;

  /// productId -> its partners, strongest first.
  final Map<String, List<ItemPairStat>> byItem;

  /// How many usable orders the numbers come from.
  final int orderCount;

  final int minCount;

  /// When the document was rebuilt, as milliseconds since the epoch. Kept
  /// as a plain int so this file stays free of Firebase types.
  final int? generatedAtMs;

  const ItemPairStats({
    required this.byItem,
    required this.orderCount,
    required this.minCount,
    this.generatedAtMs,
  });

  static const ItemPairStats empty = ItemPairStats(
    byItem: <String, List<ItemPairStat>>{},
    orderCount: 0,
    minCount: defaultMinCount,
  );

  bool get isEmpty => byItem.isEmpty;

  List<ItemPairStat> forItem(String productId) {
    return byItem[productId] ?? const <ItemPairStat>[];
  }

  /// Builds the pairs from the training transactions (sets of product ids,
  /// one set per order).
  factory ItemPairStats.buildFromTransactions(
    List<Set<String>> transactions, {
    int minCount = defaultMinCount,
    DateTime? generatedAt,
  }) {
    final itemCounts = <String, int>{};
    final pairCounts = <String, Map<String, int>>{};
    var orderCount = 0;

    for (final transaction in transactions) {
      if (transaction.isEmpty) continue;

      orderCount++;

      final items = transaction.toList()..sort();

      for (final id in items) {
        itemCounts[id] = (itemCounts[id] ?? 0) + 1;
      }

      for (var i = 0; i < items.length; i++) {
        for (var j = i + 1; j < items.length; j++) {
          final row = pairCounts.putIfAbsent(items[i], () => <String, int>{});
          row[items[j]] = (row[items[j]] ?? 0) + 1;
        }
      }
    }

    final byItem = <String, List<ItemPairStat>>{};

    void add(String from, String to, int together) {
      final fromCount = itemCounts[from] ?? 0;
      final toCount = itemCounts[to] ?? 0;

      if (fromCount == 0 || toCount == 0) return;
      if (together < minCount) return;

      final confidence = together / fromCount;
      final toSupport = orderCount == 0 ? 0.0 : toCount / orderCount;
      final lift = toSupport > 0 ? confidence / toSupport : 0.0;

      // Same rule as the Apriori rules the home rail uses: lift must be > 1.
      if (lift <= minLift + 1e-9) return;

      byItem.putIfAbsent(from, () => <ItemPairStat>[]).add(
        ItemPairStat(
          id: to,
          count: together,
          confidence: confidence,
          lift: lift,
        ),
      );
    }

    pairCounts.forEach((first, row) {
      row.forEach((second, together) {
        add(first, second, together);
        add(second, first, together);
      });
    });

    for (final entry in byItem.entries) {
      entry.value.sort((a, b) {
        final byConfidence = b.confidence.compareTo(a.confidence);
        if (byConfidence != 0) return byConfidence;

        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;

        return a.id.compareTo(b.id);
      });

      if (entry.value.length > maxPerItem) {
        entry.value.removeRange(maxPerItem, entry.value.length);
      }
    }

    return ItemPairStats(
      byItem: byItem,
      orderCount: orderCount,
      minCount: minCount,
      generatedAtMs: generatedAt?.millisecondsSinceEpoch,
    );
  }

  /// The strongest partners of [productIds], best first, without the
  /// products that are already there.
  List<ItemPairStat> suggestionsFor(
    List<String> productIds, {
    int limit = 6,
  }) {
    final excluded = productIds.toSet();
    final best = <String, ItemPairStat>{};

    for (final id in productIds) {
      for (final pair in forItem(id)) {
        if (excluded.contains(pair.id)) continue;

        final current = best[pair.id];

        if (current == null || pair.confidence > current.confidence) {
          best[pair.id] = pair;
        }
      }
    }

    final ranked = best.values.toList()
      ..sort((a, b) {
        final byConfidence = b.confidence.compareTo(a.confidence);
        if (byConfidence != 0) return byConfidence;

        return b.count.compareTo(a.count);
      });

    return ranked.take(limit).toList();
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'orderCount': orderCount,
      'minCount': minCount,
      'generatedAt': generatedAtMs,
      'items': <String, dynamic>{
        for (final entry in byItem.entries)
          entry.key: <Map<String, dynamic>>[
            for (final stat in entry.value) stat.toMap(),
          ],
      },
    };
  }

  factory ItemPairStats.fromMap(Map<String, dynamic> data) {
    final rawItems =
        (data['items'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final byItem = <String, List<ItemPairStat>>{};

    rawItems.forEach((productId, value) {
      if (value is! List) return;

      final stats = <ItemPairStat>[];

      for (final entry in value) {
        if (entry is Map) {
          stats.add(ItemPairStat.fromMap(Map<String, dynamic>.from(entry)));
        }
      }

      if (stats.isNotEmpty) byItem[productId] = stats;
    });

    return ItemPairStats(
      byItem: byItem,
      orderCount: (data['orderCount'] as num?)?.toInt() ?? 0,
      minCount: (data['minCount'] as num?)?.toInt() ?? defaultMinCount,
      generatedAtMs: (data['generatedAt'] as num?)?.toInt(),
    );
  }
}
