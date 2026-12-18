import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:breakfast_buddy/core/services/recommendation_stats_service.dart';

import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final String _ordersCollection = 'orders';

  // Create a new order
  Future<String> placeOrder({
    required String customerName,
    required String phone,
    required String address,
    required List<CartItem> items,
    required double totalPrice,
    String paymentMethod = 'Cash on Delivery',
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login before placing an order.');
    }

    if (items.isEmpty) {
      throw Exception('Your cart is empty.');
    }

    if (customerName.trim().isEmpty ||
        phone.trim().isEmpty ||
        address.trim().isEmpty) {
      throw Exception('Please complete your delivery details.');
    }

    // Supported payment methods
    const supportedMethods = ['Cash on Delivery', 'Card', 'Mobile Wallet'];

    if (!supportedMethods.contains(paymentMethod)) {
      throw Exception('Unsupported payment method.');
    }

    if (totalPrice <= 0) {
      throw Exception('Invalid order total.');
    }

    // Prepare order items
    final orderItems = items.map((item) {
      final product = item.product;

      return {
        'productId': product.id,
        'productName': product.name,
        'description': product.description,
        'imageUrl': product.imageUrl,
        'price': product.price,
        'quantity': item.quantity,
        'totalPrice': item.totalPrice,
      };
    }).toList();

    // Create Firestore order
    final orderRef = _firestore.collection(_ordersCollection).doc();

    await orderRef.set({
      'userId': user.uid,
      'customerName': customerName.trim(),
      'email': user.email ?? '',
      'phone': phone.trim(),
      'address': address.trim(),

      'items': orderItems,

      'subtotal': totalPrice,
      'total': totalPrice,

      // Payment information
      'paymentMethod': paymentMethod,
      'paymentStatus': 'pending',
      'paymentProvider': paymentMethod == 'Cash on Delivery'
          ? 'cash'
          : 'paymob',

      'paymobIntentionId': null,
      'paymobOrderId': null,
      'paymobAttemptId': null,
      'transactionId': null,

      // Order information
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return orderRef.id;
  }

  // Get all orders of the logged-in customer
  Stream<List<OrderModel>> getOrdersForCurrentUser() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection(_ordersCollection)
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
          final orders = snapshot.docs
              .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
              .toList();

          orders.sort((a, b) {
            final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            return bTime.compareTo(aTime);
          });

          return orders;
        });
  }

  // Get all restaurant orders
  Stream<List<OrderModel>> getAllOrders() {
    return _firestore.collection(_ordersCollection).snapshots().map((snapshot) {
      final orders = snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
          .toList();

      orders.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        return bTime.compareTo(aTime);
      });

      return orders;
    });
  }

  // Get orders of one customer
  Stream<List<OrderModel>> getOrdersForUser(String userId) {
    return _firestore
        .collection(_ordersCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final orders = snapshot.docs
              .map((doc) => OrderModel.fromMap(doc.id, doc.data()))
              .toList();

          orders.sort((a, b) {
            final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

            return bTime.compareTo(aTime);
          });

          return orders;
        });
  }

  // Admin: update order status
  Future<void> updateOrderStatus(OrderModel order, String newStatus) async {
    if (!OrderModel.statusFlow.contains(newStatus)) {
      throw Exception('Unknown order status.');
    }

    await _firestore.collection(_ordersCollection).doc(order.id).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Notify customer
    await _firestore
        .collection('users')
        .doc(order.userId)
        .collection('notifications')
        .add({
          'title': 'Order update',
          'body': _statusMessage(order.id, newStatus),
          'orderId': order.id,
          'status': newStatus,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });

    // A delivered or cancelled order changes what the recommender may learn
    // from, so refresh the recommendation data. Best effort: a failure here
    // must never break the status update itself.
    if (newStatus == 'delivered' || newStatus == 'cancelled') {
      unawaited(
        RecommendationStatsService.instance.rebuild().then(
          (_) {},
          onError: (Object _) {},
        ),
      );
    }
  }

  // Admin: confirm cash collection for Cash on Delivery
  Future<void> markCashPaymentCollected(String orderId) async {
    final orderRef = _firestore.collection(_ordersCollection).doc(orderId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(orderRef);

      if (!snapshot.exists) {
        throw Exception('Order not found.');
      }

      final data = snapshot.data()!;

      if (data['paymentMethod'] != 'Cash on Delivery') {
        throw Exception('This order does not use Cash on Delivery.');
      }

      if (data['paymentStatus'] == 'paid') {
        return;
      }

      transaction.update(orderRef, {
        'paymentStatus': 'paid',
        'paymentCollectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Best-effort helper to store Paymob intention/transaction details.
  // Under production Firestore rules only admins or the backend webhook
  // (Firebase Admin SDK) can update orders, so any permission error here is
  // intentionally ignored in direct test mode.
  Future<void> recordPaymobResult({
    required String orderId,
    String? intentionId,
    String? paymobOrderId,
    String? attemptId,
    String? transactionId,
    String? paymentStatus,
  }) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      if (intentionId != null && intentionId.isNotEmpty)
        'paymobIntentionId': intentionId,
      if (paymobOrderId != null && paymobOrderId.isNotEmpty)
        'paymobOrderId': paymobOrderId,
      if (attemptId != null && attemptId.isNotEmpty)
        'paymobAttemptId': attemptId,
      if (transactionId != null && transactionId.isNotEmpty)
        'transactionId': transactionId,
      if (paymentStatus != null && paymentStatus.isNotEmpty)
        'paymentStatus': paymentStatus,
    };

    try {
      await _firestore
          .collection(_ordersCollection)
          .doc(orderId)
          .update(updates);
    } catch (_) {
      // Expected when strict customer rules are active and no webhook updated
      // the order yet.
    }
  }

  // Notification message
  String _statusMessage(String orderId, String status) {
    final shortId = orderId.length > 6 ? orderId.substring(0, 6) : orderId;

    switch (status) {
      case 'preparing':
        return 'Your order #$shortId is being prepared.';

      case 'on_the_way':
        return 'Your order #$shortId is on the way.';

      case 'delivered':
        return 'Your order #$shortId was delivered. Enjoy your breakfast!';

      case 'cancelled':
        return 'Your order #$shortId was cancelled.';

      default:
        return 'Your order #$shortId is pending.';
    }
  }
}
