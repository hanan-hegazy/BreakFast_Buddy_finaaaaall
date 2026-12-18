import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/order_training_data.dart';

void main() {
  final now = DateTime.utc(2026, 12, 11, 9);

  OrderTrainingData sample() {
    return OrderTrainingData(
      orderCount: 3,
      transactions: <Set<String>>[
        <String>{'prod_croissant', 'prod_feteer'},
        <String>{'prod_croissant', 'prod_feteer'},
        <String>{'prod_pancakes', 'prod_tea'},
      ],
      orderDates: <DateTime?>[
        now.subtract(const Duration(days: 2)),
        now.subtract(const Duration(days: 20)),
        now.subtract(const Duration(days: 40)),
      ],
      itemCounts: <String, int>{
        'prod_croissant': 2,
        'prod_feteer': 2,
        'prod_pancakes': 1,
        'prod_tea': 1,
      },
      pairCounts: <String, Map<String, int>>{
        'prod_croissant': <String, int>{'prod_feteer': 2},
        'prod_pancakes': <String, int>{'prod_tea': 1},
      },
      productNames: <String, String>{
        'prod_croissant': 'Butter Croissant',
        'prod_feteer': 'Feteer Meshaltet',
      },
    );
  }

  group('OrderTrainingData aggregate document', () {
    test('round trips the pairs, the dates and the names', () {
      final original = sample();
      final restored = OrderTrainingData.fromAggregateMap(
        original.toAggregateMap(),
      );

      expect(restored.orderCount, original.orderCount);
      expect(restored.itemCounts, original.itemCounts);
      expect(restored.productNames, original.productNames);
      expect(restored.pairCount('prod_croissant', 'prod_feteer'), 2);
      expect(
        restored.confidence('prod_croissant', 'prod_feteer'),
        original.confidence('prod_croissant', 'prod_feteer'),
      );
      expect(restored.countInLastDays('prod_croissant', 30, now: now), 2);
      expect(restored.countInLastDays('prod_pancakes', 30, now: now), 0);
    });

    test('holds no customer detail at all', () {
      final map = sample().toAggregateMap();
      final text = map.toString();

      expect(text.contains('userId'), isFalse);
      expect(text.contains('address'), isFalse);
      expect(text.contains('phone'), isFalse);
    });

    test('suggestions read the same from the aggregate document', () {
      final restored = OrderTrainingData.fromAggregateMap(
        sample().toAggregateMap(),
      );

      final suggestions = restored.suggestionsFor(<String>{'prod_croissant'});

      expect(suggestions['prod_feteer'], 1.0);
    });

    test('an empty or malformed document reads back as empty', () {
      expect(
        OrderTrainingData.fromAggregateMap(<String, dynamic>{}).orderCount,
        0,
      );
      expect(
        OrderTrainingData.fromAggregateMap(<String, dynamic>{
          'orders': <dynamic>[
            <String, dynamic>{'items': <dynamic>[]},
            'nonsense',
          ],
        }).orderCount,
        0,
      );
    });
  });

  group('OrderTrainingData order filtering and demo fallback', () {
    Map<String, dynamic> makeOrder({
      required String userId,
      String status = 'delivered',
      List<String> productIds = const <String>['prod_croissant', 'prod_tea'],
    }) {
      return <String, dynamic>{
        'userId': userId,
        'status': status,
        'createdAt': now.toIso8601String(),
        'items': <Map<String, dynamic>>[
          for (final id in productIds)
            <String, dynamic>{'productId': id, 'productName': id},
        ],
      };
    }

    test('skips cancelled orders and demo orders when real orders exist', () {
      final data = OrderTrainingData.fromOrderMaps(<Map<String, dynamic>>[
        makeOrder(userId: 'cust_1', status: 'delivered'),
        makeOrder(
          userId: 'cust_2',
          status: 'cancelled',
          productIds: const <String>['prod_donut'],
        ),
        makeOrder(
          userId: OrderTrainingData.demoCustomerId,
          status: 'delivered',
          productIds: const <String>['prod_feteer', 'prod_foul'],
        ),
      ]);

      expect(data.orderCount, 1);
      expect(data.includesDemoOrders, isFalse);
      expect(data.itemCounts.containsKey('prod_donut'), isFalse);
      expect(data.itemCounts.containsKey('prod_feteer'), isFalse);
    });

    test('learns only from successful orders', () {
      Map<String, dynamic> order(
        List<String> ids, {
        String status = 'delivered',
        String paymentStatus = 'paid',
        String paymentMethod = 'Cash on Delivery',
      }) {
        return <String, dynamic>{
          ...makeOrder(userId: 'cust_1', status: status, productIds: ids),
          'paymentStatus': paymentStatus,
          'paymentMethod': paymentMethod,
        };
      }

      final data = OrderTrainingData.fromOrderMaps(<Map<String, dynamic>>[
        order(<String>['prod_a', 'prod_b']),
        // Still pending: not a purchase yet.
        order(<String>['prod_pending'], status: 'pending', paymentStatus: 'pending'),
        // Card payment failed.
        order(
          <String>['prod_failed'],
          status: 'pending',
          paymentStatus: 'failed',
          paymentMethod: 'Card',
        ),
        // Refunded.
        order(<String>['prod_refunded'], paymentStatus: 'refunded'),
        // Card order that is paid counts.
        order(
          <String>['prod_card'],
          status: 'preparing',
          paymentStatus: 'paid',
          paymentMethod: 'Card',
        ),
      ]);

      expect(data.orderCount, 2);
      expect(data.itemCounts.containsKey('prod_a'), isTrue);
      expect(data.itemCounts.containsKey('prod_card'), isTrue);
      expect(data.itemCounts.containsKey('prod_pending'), isFalse);
      expect(data.itemCounts.containsKey('prod_failed'), isFalse);
      expect(data.itemCounts.containsKey('prod_refunded'), isFalse);
    });

    test(
      'falls back to non-cancelled demo orders when no real orders exist',
      () {
        final data = OrderTrainingData.fromOrderMaps(<Map<String, dynamic>>[
          makeOrder(
            userId: OrderTrainingData.demoCustomerId,
            status: 'delivered',
            productIds: const <String>['prod_croissant', 'prod_feteer'],
          ),
          makeOrder(
            userId: OrderTrainingData.demoCustomerId,
            status: 'delivered',
            productIds: const <String>['prod_croissant', 'prod_feteer'],
          ),
          makeOrder(
            userId: OrderTrainingData.demoCustomerId,
            status: 'cancelled',
            productIds: const <String>['prod_donut'],
          ),
        ]);

        expect(data.orderCount, 2);
        expect(data.includesDemoOrders, isTrue);
        expect(data.pairCount('prod_croissant', 'prod_feteer'), 2);
        expect(data.itemCounts.containsKey('prod_donut'), isFalse);
      },
    );
  });
}
