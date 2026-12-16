import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/favorites_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/empty_state_widget.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';
import 'package:breakfast_buddy/widgets/product_card.dart';

import 'product_details_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final FavoritesService _favoritesService = FavoritesService();

  Future<void> _addProductToCart(ProductModel product) async {
    try {
      await context.read<CartProvider>().addToCart(product);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.name} added to cart'),
          duration: const Duration(milliseconds: 800),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Text(
                'Favorites',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Text(
                'The breakfasts you saved for later.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppColors.secondaryText,
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<List<ProductModel>>(
                stream: _favoritesService.getFavoriteProducts(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingWidget(
                      message: 'Loading your favorites...',
                    );
                  }

                  if (snapshot.hasError) {
                    return const EmptyStateWidget(
                      icon: Icons.favorite_border,
                      title: 'Could not load favorites',
                      message: 'Please check your connection and try again.',
                    );
                  }

                  final products = snapshot.data ?? [];

                  if (products.isEmpty) {
                    return const EmptyStateWidget(
                      icon: Icons.favorite_border,
                      title: 'No favorites yet',
                      message:
                          'Tap the heart on any product and it will be waiting for you here.',
                    );
                  }

                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: products.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.67,
                        ),
                    itemBuilder: (context, index) {
                      final product = products[index];

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailsScreen(product: product),
                            ),
                          );
                        },
                        child: ProductCard(
                          product: product,
                          onAddToCart: () {
                            _addProductToCart(product);
                          },
                        ),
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
