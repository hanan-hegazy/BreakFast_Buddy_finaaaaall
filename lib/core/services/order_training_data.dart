import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:breakfast_buddy/core/services/recommendation_engine.dart'
    show isSuccessfulOrder;

/// The orders the recommender learns from.
class OrderTrainingData {
  static const String demoCustomerId = 'demo_customer';
  static const String cancelledStatus = 'cancelled';
  static const String deliveredStatus = 'delivered';

  final int orderCount;
  final List<Set<String>> transactions;
  final List<DateTime?> orderDates;
  final Map<String, int> itemCounts;
  final Map<String, Map<String, int>> pairCounts;
  final Map<String, String> productNames;
  final bool includesDemoOrders;

  const OrderTrainingData({
    required this.orderCount,
    required this.transactions,
    required this.orderDates,
    required this.itemCounts,
    required this.pairCounts,
    required this.productNames,
    this.includesDemoOrders = false,
  });

  static const OrderTrainingData empty = OrderTrainingData(
    orderCount: 0,
    transactions: <Set<String>>[],
    orderDates: <DateTime?>[],
    itemCounts: <String, int>{},
    pairCounts: <String, Map<String, int>>{},
    productNames: <String, String>{},
    includesDemoOrders: false,
  );

  factory OrderTrainingData.fromOrderDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    bool includeDemoFallback = true,
  }) {
    return OrderTrainingData.fromOrderMaps(
      docs.map((doc) => doc.data()).toList(),
      includeDemoFallback: includeDemoFallback,
    );
  }

  factory OrderTrainingData.fromOrderMaps(
    List<Map<String, dynamic>> orders, {
    bool includeDemoFallback = true,
  }) {
    final realData = _buildFromOrderMaps(orders, includeDemo: false);

    if (realData.orderCount > 0 || !includeDemoFallback) {
      return realData;
    }

    final fallbackData = _buildFromOrderMaps(orders, includeDemo: true);

    if (fallbackData.orderCount == 0) {
      return realData;
    }

    return OrderTrainingData(
      orderCount: fallbackData.orderCount,
      transactions: fallbackData.transactions,
      orderDates: fallbackData.orderDates,
      itemCounts: fallbackData.itemCounts,
      pairCounts: fallbackData.pairCounts,
      productNames: fallbackData.productNames,
      includesDemoOrders: true,
    );
  }

  static OrderTrainingData _buildFromOrderMaps(
    List<Map<String, dynamic>> orders, {
    required bool includeDemo,
  }) {
    final transactions = <Set<String>>[];
    final orderDates = <DateTime?>[];
    final itemCounts = <String, int>{};
    final pairCounts = <String, Map<String, int>>{};
    final productNames = <String, String>{};

    for (final data in orders) {
      if (!includeDemo && (data['userId'] ?? '').toString() == demoCustomerId) {
        continue;
      }

      // Learn only from completed purchases: not cancelled, not a failed or
      // refunded payment, card orders paid, other orders delivered or paid.
      // Pending orders are not a purchase yet, so they say nothing about
      // what goes together.
      if (!isSuccessfulOrder(data)) {
        continue;
      }

      final rawItems = (data['items'] as List<dynamic>?) ?? const <dynamic>[];

      final items = <String>{};

      for (final item in rawItems.whereType<Map<String, dynamic>>()) {
        final productId = (item['productId'] ?? '').toString().trim();
        final productName = (item['productName'] ?? '').toString().trim();

        final key = productId.isNotEmpty ? productId : productName;

        if (key.isEmpty) continue;

        items.add(key);

        if (productName.isNotEmpty && !productNames.containsKey(key)) {
          productNames[key] = productName;
        }
      }

      if (items.isEmpty) continue;

      transactions.add(items);
      orderDates.add(_parseOrderDate(data['createdAt']));

      final sorted = items.toList()..sort();

      for (final id in sorted) {
        itemCounts[id] = (itemCounts[id] ?? 0) + 1;
      }

      for (var i = 0; i < sorted.length; i++) {
        for (var j = i + 1; j < sorted.length; j++) {
          final first = sorted[i];
          final second = sorted[j];

          final row = pairCounts.putIfAbsent(first, () => <String, int>{});

          row[second] = (row[second] ?? 0) + 1;
        }
      }
    }

    return OrderTrainingData(
      orderCount: transactions.length,
      transactions: transactions,
      orderDates: orderDates,
      itemCounts: itemCounts,
      pairCounts: pairCounts,
      productNames: productNames,
    );
  }

  static DateTime? _parseOrderDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory OrderTrainingData.fromAggregateMap(Map<String, dynamic> map) {
    final transactions = <Set<String>>[];
    final orderDates = <DateTime?>[];
    final itemCounts = <String, int>{};
    final pairCounts = <String, Map<String, int>>{};

    final rawOrders = (map['orders'] as List<dynamic>?) ?? const <dynamic>[];

    for (final rawOrder in rawOrders) {
      if (rawOrder is! Map) continue;

      final items = <String>{};

      for (final rawId
          in (rawOrder['items'] as List<dynamic>?) ?? const <dynamic>[]) {
        final id = rawId.toString().trim();

        if (id.isNotEmpty) {
          items.add(id);
        }
      }

      if (items.isEmpty) continue;

      transactions.add(items);

      final at = rawOrder['at'];

      orderDates.add(at is String ? DateTime.tryParse(at) : null);

      final sorted = items.toList()..sort();

      for (final id in sorted) {
        itemCounts[id] = (itemCounts[id] ?? 0) + 1;
      }

      for (var i = 0; i < sorted.length; i++) {
        for (var j = i + 1; j < sorted.length; j++) {
          final row = pairCounts.putIfAbsent(sorted[i], () => <String, int>{});

          row[sorted[j]] = (row[sorted[j]] ?? 0) + 1;
        }
      }
    }

    final productNames = <String, String>{};

    final rawNames =
        (map['productNames'] as Map<dynamic, dynamic>?) ?? const {};

    rawNames.forEach((key, value) {
      final id = key.toString();
      final name = value.toString();

      if (id.isNotEmpty && name.isNotEmpty) {
        productNames[id] = name;
      }
    });

    return OrderTrainingData(
      orderCount: transactions.length,
      transactions: transactions,
      orderDates: orderDates,
      itemCounts: itemCounts,
      pairCounts: pairCounts,
      productNames: productNames,
    );
  }

  Map<String, dynamic> toAggregateMap() {
    return <String, dynamic>{
      'orderCount': transactions.length,
      'orders': <Map<String, dynamic>>[
        for (var i = 0; i < transactions.length; i++)
          <String, dynamic>{
            'items': transactions[i].toList()..sort(),
            'at': orderDates[i]?.toUtc().toIso8601String(),
          },
      ],
      'productNames': productNames,
    };
  }

  int pairCount(String firstId, String secondId) {
    if (firstId == secondId) {
      return itemCounts[firstId] ?? 0;
    }

    final forward = pairCounts[firstId]?[secondId];

    if (forward != null) return forward;

    return pairCounts[secondId]?[firstId] ?? 0;
  }

  double confidence(String antecedentId, String consequentId) {
    final antecedentCount = itemCounts[antecedentId] ?? 0;

    if (antecedentCount == 0) return 0;

    return pairCount(antecedentId, consequentId) / antecedentCount;
  }

  int countInLastDays(String productId, int days, {DateTime? now}) {
    final from = (now ?? DateTime.now()).subtract(Duration(days: days));

    var count = 0;

    for (var i = 0; i < transactions.length; i++) {
      final date = orderDates[i];

      if (date == null || date.isBefore(from)) continue;

      if (transactions[i].contains(productId)) {
        count++;
      }
    }

    return count;
  }

  Map<String, double> suggestionsFor(Set<String> currentIds, {int limit = 20}) {
    if (currentIds.isEmpty) {
      return const <String, double>{};
    }

    final best = <String, double>{};

    for (final antecedent in currentIds) {
      if ((itemCounts[antecedent] ?? 0) == 0) continue;

      for (final candidate in itemCounts.keys) {
        if (currentIds.contains(candidate)) continue;

        final value = confidence(antecedent, candidate);

        if (value <= 0) continue;

        if (value > (best[candidate] ?? 0)) {
          best[candidate] = value;
        }
      }
    }

    if (best.isEmpty) {
      return const <String, double>{};
    }

    final sorted = best.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return <String, double>{
      for (final entry in sorted.take(limit)) entry.key: entry.value,
    };
  }
}

/// Loads and caches order training data.
class OrderTrainingDataLoader {
  OrderTrainingDataLoader._();

  static final OrderTrainingDataLoader instance = OrderTrainingDataLoader._();

  static const Duration _cacheLifetime = Duration(minutes: 5);
  static const int _maxOrders = 500;

  static const String collection = 'stats';
  static const String document = 'order_signals';

  OrderTrainingData? _cached;
  DateTime? _cachedAt;
  Future<OrderTrainingData>? _inFlight;

  Future<OrderTrainingData> load({bool forceRefresh = false}) {
    final cached = _cached;
    final cachedAt = _cachedAt;

    if (!forceRefresh &&
        cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheLifetime) {
      return Future<OrderTrainingData>.value(cached);
    }

    final inFlight = _inFlight;

    if (inFlight != null) return inFlight;

    final future = _read();
    _inFlight = future;

    return future;
  }

  Future<OrderTrainingData> _read() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(collection)
          .doc(document)
          .get();

      final aggregate = snapshot.data();

      if (aggregate != null) {
        final data = OrderTrainingData.fromAggregateMap(aggregate);

        if (data.orderCount > 0) {
          _cached = data;
          _cachedAt = DateTime.now();

          return data;
        }
      }

      return await loadFromOrders();
    } catch (_) {
      return _cached ?? OrderTrainingData.empty;
    } finally {
      _inFlight = null;
    }
  }

  Future<OrderTrainingData> loadFromOrders() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .limit(_maxOrders)
          .get();

      final data = OrderTrainingData.fromOrderDocs(snapshot.docs);

      _cached = data;
      _cachedAt = DateTime.now();

      return data;
    } catch (_) {
      return _cached ?? OrderTrainingData.empty;
    }
  }
}
