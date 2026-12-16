import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String orderId;
  final String status;
  final bool isRead;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.orderId,
    required this.status,
    required this.isRead,
    required this.createdAt,
  });
}

// Reads the customer's notification inbox at
// users/{uid}/notifications. The admin side writes here when an
// order status changes.
class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>>? _notificationsCollection() {
    final user = _auth.currentUser;

    if (user == null) return null;

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('notifications');
  }

  Stream<List<AppNotification>> getNotifications() {
    final collection = _notificationsCollection();

    if (collection == null) {
      return Stream.value([]);
    }

    return collection.snapshots().map((snapshot) {
      final notifications = snapshot.docs.map((doc) {
        final data = doc.data();

        return AppNotification(
          id: doc.id,
          title: data['title'] ?? '',
          body: data['body'] ?? '',
          orderId: data['orderId'] ?? '',
          status: data['status'] ?? '',
          isRead: data['isRead'] ?? false,
          createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
        );
      }).toList();

      notifications.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });

      return notifications;
    });
  }

  Future<void> markAsRead(String notificationId) async {
    final collection = _notificationsCollection();

    if (collection == null) return;

    await collection.doc(notificationId).update({'isRead': true});
  }

  Future<void> markAllAsRead(List<AppNotification> notifications) async {
    final collection = _notificationsCollection();

    if (collection == null) return;

    final batch = _firestore.batch();

    for (final notification in notifications) {
      if (!notification.isRead) {
        batch.update(collection.doc(notification.id), {'isRead': true});
      }
    }

    await batch.commit();
  }
}
