import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppUser {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String role;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.role,
    required this.createdAt,
  });
}

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> createUserProfile({
    required User user,
    required String name,
  }) async {
    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email,
      'role': 'customer',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getUserProfile(
    String uid,
  ) async {
    return await _firestore.collection('users').doc(uid).get();
  }

  Future<void> updateDeliveryDetails({
    required String uid,
    required String phone,
    required String address,
  }) async {
    await _firestore.collection('users').doc(uid).set({
      'phone': phone.trim(),
      'address': address.trim(),
    }, SetOptions(merge: true));
  }

  // Admin: all registered users.
  Stream<List<AppUser>> getAllUsers() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      final users = snapshot.docs.map((doc) {
        final data = doc.data();

        return AppUser(
          uid: doc.id,
          name: data['name'] ?? '',
          email: data['email'] ?? '',
          phone: data['phone'] ?? '',
          address: data['address'] ?? '',
          role: data['role'] ?? 'customer',
          createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
        );
      }).toList();

      users.sort((a, b) => a.name.compareTo(b.name));

      return users;
    });
  }
}
