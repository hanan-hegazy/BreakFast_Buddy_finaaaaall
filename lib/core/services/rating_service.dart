import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:breakfast_buddy/core/services/rating_totals.dart';

/// Ratings for delivered products.
///
/// The rating itself lives in its own collection, and the product's running
/// average is updated in the same transaction. Products are admin managed in
/// the Firestore rules, so if that update is refused the rating is still
/// saved on its own and the screen keeps working.
class RatingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String collection = 'ratings';

  String? get _userId => _auth.currentUser?.uid;

  String _documentId(String userId, String productId) {
    return '${userId}_$productId';
  }

  /// What this customer already gave the product, or null.
  Future<int?> starsFor(String productId) async {
    final userId = _userId;

    if (userId == null) return null;

    try {
      final snapshot = await _firestore
          .collection(collection)
          .doc(_documentId(userId, productId))
          .get();
      final stars = snapshot.data()?['stars'];

      return stars is num ? stars.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  /// Saves the rating and moves the product average. Throws only when the
  /// rating itself could not be saved, so the caller can tell the customer.
  Future<void> rateProduct({
    required String productId,
    required int stars,
    String? orderId,
  }) async {
    final userId = _userId;

    if (userId == null) return;

    final ratingRef = _firestore
        .collection(collection)
        .doc(_documentId(userId, productId));
    final productRef = _firestore.collection('products').doc(productId);

    try {
      await _firestore.runTransaction((transaction) async {
        final ratingSnapshot = await transaction.get(ratingRef);
        final productSnapshot = await transaction.get(productRef);

        final previous = ratingSnapshot.data()?['stars'];
        final previousStars = previous is num ? previous.toInt() : null;

        final current = RatingTotals(
          sum: (productSnapshot.data()?['ratingSum'] as num?)?.toDouble() ?? 0,
          count: (productSnapshot.data()?['ratingCount'] as num?)?.toInt() ?? 0,
        );

        final next = RatingTotals.apply(
          current: current,
          stars: stars,
          previousStars: previousStars,
        );

        transaction.set(
          ratingRef,
          _ratingPayload(
            userId: userId,
            productId: productId,
            stars: stars,
            orderId: orderId,
            isFirst: previousStars == null,
          ),
        );

        if (productSnapshot.exists) {
          transaction.update(productRef, <String, dynamic>{
            'ratingSum': next.sum,
            'ratingCount': next.count,
            'ratingAvg': next.average,
          });
        }
      });

      return;
    } catch (_) {
      // Either the products document is admin only, or the transaction was
      // refused. Keep the rating; the average can be rebuilt later.
    }

    await ratingRef.set(
      _ratingPayload(
        userId: userId,
        productId: productId,
        stars: stars,
        orderId: orderId,
        isFirst: true,
      ),
    );
  }

  /// Recomputes ratingAvg / ratingCount on every product from the ratings
  /// collection. Runs from the admin dashboard, so the averages can be
  /// rebuilt even if a customer's write to the products document is
  /// refused by the rules. Returns how many products were updated.
  Future<int> rebuildProductRatings() async {
    final snapshot = await _firestore.collection(collection).get();

    final totals = <String, RatingTotals>{};

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final productId = (data['productId'] ?? '').toString();
      final stars = data['stars'];

      if (productId.isEmpty || stars is! num) continue;

      totals[productId] = RatingTotals.apply(
        current: totals[productId] ?? RatingTotals.empty,
        stars: stars.toInt(),
      );
    }

    if (totals.isEmpty) return 0;

    final batch = _firestore.batch();

    totals.forEach((productId, total) {
      batch.set(
        _firestore.collection('products').doc(productId),
        <String, dynamic>{
          'ratingSum': total.sum,
          'ratingCount': total.count,
          'ratingAvg': total.average,
        },
        SetOptions(merge: true),
      );
    });

    await batch.commit();

    return totals.length;
  }

  Map<String, dynamic> _ratingPayload({
    required String userId,
    required String productId,
    required int stars,
    required String? orderId,
    required bool isFirst,
  }) {
    return <String, dynamic>{
      'userId': userId,
      'productId': productId,
      'stars': stars,
      'orderId': orderId,
      'updatedAt': FieldValue.serverTimestamp(),
      if (isFirst) 'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
