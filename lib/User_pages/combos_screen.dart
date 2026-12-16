import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/core/services/recommendation_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/app_image.dart';
import 'package:breakfast_buddy/widgets/empty_state_widget.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

// Smart Meal Combos: product pairs that customers often order together.
// The pairs come from the Apriori association rules built from the
// real orders stored in Firestore.
class CombosScreen extends StatelessWidget {
  const CombosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final RecommendationService recommendationService = RecommendationService();
    const ProductService productService = ProductService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: AppColors.primaryBrown),
        ),
        title: Text(
          'Smart Meal Combos',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryBrown,
          ),
        ),
      ),
      body: FutureBuilder<List<ComboSuggestion>>(
        future: recommendationService.getComboSuggestions(),
        builder: (context, rulesSnapshot) {
          if (rulesSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget(message: 'Building smart combos...');
          }

          if (rulesSnapshot.hasError) {
            return const EmptyStateWidget(
              icon: Icons.auto_awesome,
              title: 'Could not build combos',
              message: 'Please check your connection and try again.',
            );
          }

          final combos = rulesSnapshot.data ?? [];

          if (combos.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.auto_awesome,
              title: 'No combos yet',
              message:
                  'Combos appear automatically once enough orders are placed. They are built from what customers order together.',
            );
          }

          return StreamBuilder<List<ProductModel>>(
            stream: productService.getAllAvailableProducts(),
            builder: (context, productsSnapshot) {
              final products = productsSnapshot.data ?? [];
              final productsById = {for (final p in products) p.id: p};
              final productsByName = {for (final p in products) p.name: p};

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                itemCount: combos.length,
                itemBuilder: (context, index) {
                  final combo = combos[index];
                  final first =
                      productsById[combo.firstProductId] ??
                      productsByName[combo.firstName];
                  final second =
                      productsById[combo.secondProductId] ??
                      productsByName[combo.secondName];
                  final firstName = first?.name ?? combo.firstName;
                  final secondName = second?.name ?? combo.secondName;
                  final confidencePercent = (combo.confidence * 100).round();

                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.peachBorder),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryBrown.withOpacity(0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              size: 17,
                              color: AppColors.orange,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Perfect together',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryBrown,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.peach,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Text(
                                '$confidencePercent% match',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryBrown,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 13),

                        Row(
                          children: [
                            Expanded(child: _comboProduct(firstName, first)),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(
                                Icons.add,
                                color: AppColors.orange,
                                size: 22,
                              ),
                            ),
                            Expanded(child: _comboProduct(secondName, second)),
                          ],
                        ),

                        const SizedBox(height: 13),

                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            onPressed: (first == null || second == null)
                                ? null
                                : () async {
                                    final cart = context.read<CartProvider>();

                                    try {
                                      await cart.addToCart(first);
                                      await cart.addToCart(second);

                                      if (!context.mounted) return;

                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Combo added to cart'),
                                          duration: Duration(milliseconds: 800),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    } catch (error) {
                                      if (!context.mounted) return;

                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            error.toString().replaceFirst(
                                              'Exception: ',
                                              '',
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            icon: const Icon(
                              Icons.shopping_bag_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Add combo to cart',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBrown,
                              foregroundColor: AppColors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                          ),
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
    );
  }

  Widget _comboProduct(String name, ProductModel? product) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.softCream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.creamBorder),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 62,
              height: 62,
              child: AppImage(imageUrl: product?.imageUrl ?? ''),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            product != null
                ? '${product.price.toStringAsFixed(0)} EGP'
                : 'Not on the menu now',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
