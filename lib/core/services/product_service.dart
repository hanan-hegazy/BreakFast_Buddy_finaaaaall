import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:breakfast_buddy/models/product_model.dart';

class ProductService {
  const ProductService();

  // Get products by category
  Stream<List<ProductModel>> getProductsByCategory(String categoryId) {
    return FirebaseFirestore.instance
        .collection('products')
        .where('categoryId', isEqualTo: categoryId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) {
                return ProductModel.fromMap(doc.id, doc.data());
              })
              .where((product) => product.isAvailable)
              .toList();
        });
  }

  // Get all available products
  Stream<List<ProductModel>> getAllAvailableProducts() {
    return FirebaseFirestore.instance
        .collection('products')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) {
                return ProductModel.fromMap(doc.id, doc.data());
              })
              .where((product) => product.isAvailable)
              .toList();
        });
  }

  // Admin: every product, including unavailable ones.
  Stream<List<ProductModel>> getAllProductsForAdmin() {
    return FirebaseFirestore.instance
        .collection('products')
        .snapshots()
        .map((snapshot) {
          final products = snapshot.docs
              .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
              .toList();

          products.sort((a, b) => a.name.compareTo(b.name));

          return products;
        });
  }

  // Admin: add a new product. Returns the new product id.
  Future<String> addProduct(ProductModel product) async {
    final document = await FirebaseFirestore.instance
        .collection('products')
        .add({
          'name': product.name.trim(),
          'description': product.description.trim(),
          'price': product.price,
          'imageUrl': product.imageUrl.trim(),
          'categoryId': product.categoryId,
          'subCategory': product.subCategory.trim(),
          'isAvailable': product.isAvailable,
          'createdAt': FieldValue.serverTimestamp(),
        });

    return document.id;
  }

  // Admin: update an existing product.
  Future<void> updateProduct(ProductModel product) async {
    await FirebaseFirestore.instance
        .collection('products')
        .doc(product.id)
        .update({
          'name': product.name.trim(),
          'description': product.description.trim(),
          'price': product.price,
          'imageUrl': product.imageUrl.trim(),
          'categoryId': product.categoryId,
          'subCategory': product.subCategory.trim(),
          'isAvailable': product.isAvailable,
        });
  }

  // Admin: switch a product between available and unavailable.
  Future<void> setProductAvailability(
    String productId,
    bool isAvailable,
  ) async {
    await FirebaseFirestore.instance.collection('products').doc(productId).update({
      'isAvailable': isAvailable,
    });
  }

  // Admin: delete a product.
  Future<void> deleteProduct(String productId) async {
    await FirebaseFirestore.instance
        .collection('products')
        .doc(productId)
        .delete();
  }
}
