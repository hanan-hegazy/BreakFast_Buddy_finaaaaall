import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/category_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/models/category_model.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/widgets/app_image.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

import 'edit_product_screen.dart';
import 'add_product_screen.dart';

class ManageProductsScreen extends StatefulWidget {
  const ManageProductsScreen({super.key});

  @override
  State<ManageProductsScreen> createState() => _ManageProductsScreenState();
}

class _ManageProductsScreenState extends State<ManageProductsScreen> {
  final ProductService _productService = const ProductService();
  final CategoryService _categoryService = const CategoryService();

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete(ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Delete product?',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBrown,
            ),
          ),
          content: Text(
            '"${product.name}" will be removed from the menu. Old orders will keep its name and price.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.6,
              color: AppColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.secondaryText),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Color(0xFFC65B4E),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        await _productService.deleteProduct(product.id);

        if (!mounted) return;

        _showMessage('${product.name} deleted');
      } catch (error) {
        if (!mounted) return;

        _showMessage('Could not delete the product.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddProductScreen()),
          );
        },
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.white,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Text(
                'Manage Products',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.trim();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search products...',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.mutedText,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppColors.mutedText,
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: AppColors.peachBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: AppColors.peachBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(
                      color: AppColors.orange,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<List<CategoryModel>>(
                stream: _categoryService.getAllCategoriesForAdmin(),
                builder: (context, categoriesSnapshot) {
                  final categories = categoriesSnapshot.data ?? [];
                  final categoryNames = {
                    for (final category in categories)
                      category.id: category.name,
                  };

                  return StreamBuilder<List<ProductModel>>(
                    stream: _productService.getAllProductsForAdmin(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const LoadingWidget(
                          message: 'Loading products...',
                        );
                      }

                      if (snapshot.hasError) {
                        return const Center(
                          child: Text(
                            'Could not load products.',
                            style: TextStyle(color: AppColors.secondaryText),
                          ),
                        );
                      }

                      final products = snapshot.data ?? [];

                      final filtered = _searchQuery.isEmpty
                          ? products
                          : products.where((product) {
                              return product.name.toLowerCase().contains(
                                _searchQuery.toLowerCase(),
                              );
                            }).toList();

                      if (filtered.isEmpty) {
                        return Center(
                          child: Text(
                            products.isEmpty
                                ? 'No products yet. Tap + to add the first one.'
                                : 'No products match your search.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 90),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final product = filtered[index];

                          return Container(
                            margin: const EdgeInsets.only(bottom: 11),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.creamBorder),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 55,
                                    height: 55,
                                    child: AppImage(
                                      imageUrl: product.imageUrl,
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 12),

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${categoryNames[product.categoryId] ?? 'No category'} • ${product.price.toStringAsFixed(0)} EGP',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          color: AppColors.secondaryText,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            product.isAvailable
                                                ? 'Available'
                                                : 'Hidden',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: product.isAvailable
                                                  ? const Color(0xFF4E9A51)
                                                  : AppColors.mutedText,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          SizedBox(
                                            height: 26,
                                            child: Switch(
                                              value: product.isAvailable,
                                              activeColor: AppColors.orange,
                                              onChanged: (value) async {
                                                try {
                                                  await _productService
                                                      .setProductAvailability(
                                                        product.id,
                                                        value,
                                                      );
                                                } catch (error) {
                                                  if (!context.mounted) return;

                                                  _showMessage(
                                                    'Could not update the product.',
                                                  );
                                                }
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                Column(
                                  children: [
                                    IconButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => EditProductScreen(
                                              product: product,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 20,
                                        color: AppColors.primaryBrown,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        _confirmDelete(product);
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: Color(0xFFC65B4E),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
