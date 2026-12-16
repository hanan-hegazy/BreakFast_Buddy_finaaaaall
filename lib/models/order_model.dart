import 'package:cloud_firestore/cloud_firestore.dart';

class OrderItemModel {
  final String productId;
  final String productName;
  final String description;
  final String imageUrl;
  final double price;
  final int quantity;

  const OrderItemModel({
    required this.productId,
    required this.productName,
    required this.description,
    required this.imageUrl,
    required this.price,
    required this.quantity,
  });

  double get totalPrice => price * quantity;

  factory OrderItemModel.fromMap(Map<String, dynamic> data) {
    return OrderItemModel(
      productId: data['productId'] ?? '',
      productName: data['productName'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      price: (data['price'] as num?)?.toDouble() ?? 0.0,
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

class OrderModel {
  final String id;
  final String userId;
  final String customerName;
  final String email;
  final String phone;
  final String address;
  final List<OrderItemModel> items;
  final double subtotal;
  final double total;
  final String paymentMethod;
  final String paymentStatus;
  final String status;
  final DateTime? createdAt;

  const OrderModel({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.email,
    required this.phone,
    required this.address,
    required this.items,
    required this.subtotal,
    required this.total,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    required this.createdAt,
  });

  // The order statuses used across the app, in their normal flow order.
  static const List<String> statusFlow = [
    'pending',
    'preparing',
    'on_the_way',
    'delivered',
    'cancelled',
  ];

  int get itemCount {
    return items.fold(0, (total, item) => total + item.quantity);
  }

  factory OrderModel.fromMap(String id, Map<String, dynamic> data) {
    final rawItems = (data['items'] as List<dynamic>?) ?? [];

    return OrderModel(
      id: id,
      userId: data['userId'] ?? '',
      customerName: data['customerName'] ?? '',
      email: data['email'] ?? '',
      phone: data['phone'] ?? '',
      address: data['address'] ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map((item) => OrderItemModel.fromMap(item))
          .toList(),
      subtotal: (data['subtotal'] as num?)?.toDouble() ?? 0.0,
      total: (data['total'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: data['paymentMethod'] ?? 'Cash on Delivery',
      paymentStatus: data['paymentStatus'] ?? 'pending',
      status: data['status'] ?? 'pending',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
