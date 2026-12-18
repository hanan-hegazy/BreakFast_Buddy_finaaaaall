import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:breakfast_buddy/core/services/item_pair_stats.dart';
import 'package:breakfast_buddy/core/services/recommendation_engine.dart';
import 'package:breakfast_buddy/core/services/order_training_data.dart';
import 'package:flutter/material.dart';

/// Reads and rebuilds the one document the "goes well with" rows use:
/// stats/item_pairs.
class RecommendationStatsService {
  RecommendationStatsService._();

  static final RecommendationStatsService instance =
      RecommendationStatsService._();

  factory RecommendationStatsService() => instance;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String collection = 'stats';
  static const String document = 'item_pairs';
  static const String signalsDocument = 'order_signals';

  static const int minCount = 2;
  static const Duration _cacheLifetime = Duration(minutes: 10);

  ItemPairStats? _cached;
  DateTime? _cachedAt;
  Future<ItemPairStats?>? _inFlight;

  bool _lastRebuildUsedDemoOrders = false;

  bool get lastRebuildUsedDemoOrders => _lastRebuildUsedDemoOrders;

  DocumentReference<Map<String, dynamic>> get _statsDocument {
    return _firestore.collection(collection).doc(document);
  }

  Future<ItemPairStats?> load({bool forceRefresh = false}) {
    final cached = _cached;
    final cachedAt = _cachedAt;

    if (!forceRefresh &&
        cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheLifetime) {
      return Future<ItemPairStats?>.value(cached);
    }

    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;

    final future = _read();
    _inFlight = future;

    return future;
  }

  Future<ItemPairStats?> _read() async {
    try {
      final snapshot = await _statsDocument.get();
      final data = snapshot.data();

      if (data == null) return null;

      final stats = ItemPairStats.fromMap(data);

      if (stats.isEmpty) return null;

      _cached = stats;
      _cachedAt = DateTime.now();

      return stats;
    } catch (_) {
      return _cached;
    } finally {
      _inFlight = null;
    }
  }

  Future<ItemPairStats> rebuild() async {
    final training = await OrderTrainingDataLoader.instance.loadFromOrders();

    final stats = ItemPairStats.buildFromTransactions(
      training.transactions,
      minCount: minCount,
      generatedAt: DateTime.now(),
    );

    await _statsDocument.set(stats.toMap());

    await _firestore.collection(collection).doc(signalsDocument).set(
      <String, dynamic>{
        ...training.toAggregateMap(),
        'generatedAt': FieldValue.serverTimestamp(),
      },
    );

    await _saveRules(training);

    _cached = stats;
    _cachedAt = DateTime.now();
    _lastRebuildUsedDemoOrders = training.includesDemoOrders;

    return stats;
  }

  Future<void> _saveRules(OrderTrainingData training) async {
    const apriori = Apriori(minSupport: 0.005, minConfidence: 0.2, minCount: 2);

    debugPrint('Training orders: ${training.orderCount}');
    debugPrint('Unique products: ${training.itemCounts.length}');
    debugPrint('Transactions: ${training.transactions.length}');

    final testRules = apriori.run(training.transactions);

    debugPrint('Rules before lift filter: ${testRules.length}');
    debugPrint(
      'Rules after lift filter: '
      '${testRules.where((r) => r.lift > 1).length}',
    );

    final rules = training.orderCount < minTransactions
        ? <AssociationRule>[]
        : testRules.where((r) => r.lift > 1).take(500).toList();

    final popular = training.itemCounts.keys.toList()
      ..sort(
        (a, b) => training.itemCounts[b]!.compareTo(training.itemCounts[a]!),
      );

    final events = await _firestore
        .collection('rec_events')
        .where('surface', isEqualTo: 'home_recommended')
        .limit(2000)
        .get();

    final orders = await _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .limit(500)
        .get();

    final products = await _firestore.collection('products').get();

    final available = {
      for (final d in products.docs)
        if (d.data()['isAvailable'] != false) d.id,
    };

    final covered = {
      for (final r in rules) ...r.consequent,
    }.intersection(available);

    final metrics = evaluate(
      [
        for (final d in events.docs)
          {...d.data(), 'at': (d.data()['createdAt'] as Timestamp?)?.toDate()},
      ],
      [
        for (final d in orders.docs)
          if (isSuccessfulOrder(d.data()) && d.data()['createdAt'] != null)
            (
              userId: '${d.data()['userId']}',
              items: {
                for (final i in (d.data()['items'] as List? ?? const []))
                  '${i['productId']}',
              },
              at: (d.data()['createdAt'] as Timestamp).toDate(),
            ),
      ],
    );

    await _firestore.collection(collection).doc('association_rules').set({
      'generatedAt': FieldValue.serverTimestamp(),
      'transactionCount': training.orderCount,
      'ruleCount': rules.length,
      'popular': popular,
      'rules': [
        for (final r in rules)
          {
            'antecedent': r.antecedent.toList(),
            'consequent': r.consequent.toList(),
            'support': r.support,
            'confidence': r.confidence,
            'lift': r.lift,
          },
      ],
      'evaluation': {
        ...metrics,
        'coverage': available.isEmpty
            ? null
            : covered.length / available.length,
      },
    });

    debugPrint('Saved association rules: ${rules.length}');
  }
}
