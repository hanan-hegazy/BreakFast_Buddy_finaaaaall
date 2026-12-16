import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/order_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/empty_state_widget.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

// My Usual Breakfast: the products the customer orders most often,
// counted from their own order history, with one-tap reorder.
class MyUsualScreen extends StatelessWidget {
  const MyUsualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final OrderService orderService = OrderService();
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
          'My Usual Breakfast',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryBrown,
          ),
        ),
      ),
      body: StreamBuilder<List<OrderModel>>(
        stream: orderService.getOrdersForCurrentUser(),
        builder: (context, ordersSnapshot) {
          if (ordersSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget(message: 'Finding your usuals...');
          }

          if (ordersSnapshot.hasError) {
            return const EmptyStateWidget(
              icon: Icons.coffee_outlined,
              title: 'Could not load your orders',
              message: 'Please check your connection and try again.',
            );
          }

          final orders = ordersSnapshot.data ?? [];

          // Count how many times each product was ordered.
          final counts = <String, int>{};
          for (final order in orders) {
            for (final item in order.items) {
              counts[item.productName] =
                  (counts[item.productName] ?? 0) + item.quantity;
            }
          }

          if (counts.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.coffee_outlined,
              title: 'No usuals yet',
              message:
                  'Order a few breakfasts and your most loved products will show up here.',
            );
          }

          final rankedNames = counts.keys.toList()
            ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

          return StreamBuilder<List<ProductModel>>(
            stream: productService.getAllAvailableProducts(),
            builder: (context, productsSnapshot) {
              final products = productsSnapshot.data ?? [];
              final productsByName = {for (final p in products) p.name: p};

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                itemCount: rankedNames.length,
                itemBuilder: (context, index) {
                  final name = rankedNames[index];
                  final times = counts[name]!;
                  final product = productsByName[name];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.creamBorder),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryBrown.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.peach,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.repeat,
                            color: AppColors.primaryBrown,
                            size: 21,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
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
                                'Ordered $times ${times == 1 ? 'time' : 'times'}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (product != null)
                          ElevatedButton(
                            onPressed: () async {
                              try {
                                await context
                                    .read<CartProvider>()
                                    .addToCart(product);

                                if (!context.mounted) return;

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('$name added to cart'),
                                    duration: const Duration(
                                      milliseconds: 800,
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              } catch (error) {
                                if (!context.mounted) return;

                                ScaffoldMessenger.of(context).showSnackBar(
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
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.orange,
                              foregroundColor: AppColors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 9,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: const Text(
                              'Reorder',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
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
}
