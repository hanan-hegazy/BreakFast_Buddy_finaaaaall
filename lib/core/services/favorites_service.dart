import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:breakfast_buddy/models/product_model.dart';

// Stores the customer's favorite products in
// users/{uid}/favorites/{productId}.
class FavoritesService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>>? _favoritesCollection() {
    final user = _auth.currentUser;

    if (user == null) return null;

    return _firestore.collection('users').doc(user.uid).collection('favorites');
  }

  // The ids of the products the customer marked as favorite.
  Stream<Set<String>> getFavoriteIds() {
    final collection = _favoritesCollection();

    if (collection == null) {
      return Stream.value(<String>{});
    }

    return collection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => doc.id).toSet();
    });
  }

  Future<bool> isFavorite(String productId) async {
    final collection = _favoritesCollection();

    if (collection == null) return false;

    final document = await collection.doc(productId).get();

    return document.exists;
  }

  // Adds the product to favorites, or removes it if it is already there.
  Future<bool> toggleFavorite(ProductModel product) async {
    final collection = _favoritesCollection();

    if (collection == null) {
      throw Exception('Please log in to save favorites.');
    }

    final document = collection.doc(product.id);
    final snapshot = await document.get();

    if (snapshot.exists) {
      await document.delete();
      return false;
    }

    await document.set({
      'productId': product.id,
      'name': product.name,
      'description': product.description,
      'price': product.price,
      'imageUrl': product.imageUrl,
      'categoryId': product.categoryId,
      'subCategory': product.subCategory,
      'isAvailable': product.isAvailable,
      'addedAt': FieldValue.serverTimestamp(),
    });

    return true;
  }

  // The full favorite products for the favorites screen.
  Stream<List<ProductModel>> getFavoriteProducts() {
    final collection = _favoritesCollection();

    if (collection == null) {
      return Stream.value([]);
    }

    return collection.snapshots().map((snapshot) {
      final products = snapshot.docs.map((doc) {
        final data = doc.data();

        return ProductModel(
          id: doc.id,
          name: data['name'] ?? '',
          description: data['description'] ?? '',
          price: (data['price'] as num?)?.toDouble() ?? 0.0,
          imageUrl: data['imageUrl'] ?? '',
          categoryId: data['categoryId'] ?? '',
          subCategory: data['subCategory'] ?? '',
          isAvailable: data['isAvailable'] ?? true,
        );
      }).toList();

      return products;
    });
  }
}
