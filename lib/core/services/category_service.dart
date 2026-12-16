import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:breakfast_buddy/models/category_model.dart';

class CategoryService {
  const CategoryService();

  Stream<List<CategoryModel>> getCategories() {
    return FirebaseFirestore.instance
        .collection('categories')
        .orderBy('sortOrder')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) {
                return CategoryModel.fromMap(doc.id, doc.data());
              })
              .where((category) => category.isActive)
              .toList();
        });
  }

  // Admin: every category, including inactive ones.
  Stream<List<CategoryModel>> getAllCategoriesForAdmin() {
    return FirebaseFirestore.instance
        .collection('categories')
        .orderBy('sortOrder')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) {
                return CategoryModel.fromMap(doc.id, doc.data());
              })
              .toList();
        });
  }

  // Admin: add a new category. Returns the new category id.
  Future<String> addCategory(CategoryModel category) async {
    final document = await FirebaseFirestore.instance
        .collection('categories')
        .add({
          'name': category.name.trim(),
          'description': category.description.trim(),
          'imageUrl': category.imageUrl.trim(),
          'badge': category.badge.trim(),
          'isActive': category.isActive,
          'sortOrder': category.sortOrder,
          'createdAt': FieldValue.serverTimestamp(),
        });

    return document.id;
  }

  // Admin: update an existing category.
  Future<void> updateCategory(CategoryModel category) async {
    await FirebaseFirestore.instance
        .collection('categories')
        .doc(category.id)
        .update({
          'name': category.name.trim(),
          'description': category.description.trim(),
          'imageUrl': category.imageUrl.trim(),
          'badge': category.badge.trim(),
          'isActive': category.isActive,
          'sortOrder': category.sortOrder,
        });
  }

  // Admin: delete a category.
  Future<void> deleteCategory(String categoryId) async {
    await FirebaseFirestore.instance
        .collection('categories')
        .doc(categoryId)
        .delete();
  }
}
