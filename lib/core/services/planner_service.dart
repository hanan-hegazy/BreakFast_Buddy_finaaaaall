import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// The weekly breakfast planner.
//
// Each day of the week is one document in users/{uid}/planner/{day}
// holding the list of product names the customer picked for that day.
// Product names are stored (not ids) so the plan still reads well even
// if a product is removed later.
class PlannerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const List<String> weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  CollectionReference<Map<String, dynamic>>? _plannerCollection() {
    final user = _auth.currentUser;

    if (user == null) return null;

    return _firestore.collection('users').doc(user.uid).collection('planner');
  }

  // The saved plan as {day: [product names]}.
  Stream<Map<String, List<String>>> getPlan() {
    final collection = _plannerCollection();

    if (collection == null) {
      return Stream.value({});
    }

    return collection.snapshots().map((snapshot) {
      final plan = <String, List<String>>{};

      for (final doc in snapshot.docs) {
        final names = (doc.data()['productNames'] as List<dynamic>?) ?? [];
        plan[doc.id] = names.whereType<String>().toList();
      }

      return plan;
    });
  }

  Future<void> saveDay(String day, List<String> productNames) async {
    final collection = _plannerCollection();

    if (collection == null) {
      throw Exception('Please log in to save your breakfast plan.');
    }

    if (!weekDays.contains(day)) return;

    await collection.doc(day).set({
      'day': day,
      'productNames': productNames,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearDay(String day) async {
    final collection = _plannerCollection();

    if (collection == null) return;

    await collection.doc(day).delete();
  }
}
