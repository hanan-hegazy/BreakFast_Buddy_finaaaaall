import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/order_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/features/auth/services/user_service.dart';
import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';
import 'package:breakfast_buddy/widgets/order_card.dart';
import 'package:breakfast_buddy/Admin_pages/power_bi_dashboard_screen.dart';

import 'admin_order_details_screen.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBrown,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _analyticsCard(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PowerBIDashboardScreen()),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.creamBorder),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBrown.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.peach,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.analytics_outlined,
                color: AppColors.primaryBrown,
                size: 24,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Business Analytics',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'View sales, products and business insights',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppColors.secondaryText,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final OrderService orderService = OrderService();
    const ProductService productService = ProductService();
    final UserService userService = UserService();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<List<OrderModel>>(
          stream: orderService.getAllOrders(),
          builder: (context, ordersSnapshot) {
            if (ordersSnapshot.connectionState == ConnectionState.waiting) {
              return const LoadingWidget(message: 'Loading dashboard...');
            }

            final orders = ordersSnapshot.data ?? [];

            final today = DateTime.now();
            final startOfToday = DateTime(today.year, today.month, today.day);

            final todayOrders = orders.where((order) {
              final createdAt = order.createdAt;
              return createdAt != null && createdAt.isAfter(startOfToday);
            }).toList();

            final pendingCount = orders.where((order) {
              return order.status == 'pending';
            }).length;

            final totalRevenue = orders
                .where((order) => order.status == 'delivered')
                .fold(0.0, (sum, order) => sum + order.total);

            final recentOrders = orders.take(5).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard',
                    style: GoogleFonts.outfit(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A quick look at your restaurant today.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 20),

                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 13,
                    mainAxisSpacing: 13,
                    childAspectRatio: 1.25,
                    children: [
                      _statCard(
                        icon: Icons.payments_outlined,
                        label: 'Total revenue',
                        value: '${totalRevenue.toStringAsFixed(0)} EGP',
                        color: AppColors.orange,
                      ),
                      _statCard(
                        icon: Icons.receipt_long_outlined,
                        label: 'Orders today',
                        value: '${todayOrders.length}',
                        color: AppColors.honey,
                      ),
                      _statCard(
                        icon: Icons.schedule,
                        label: 'Pending orders',
                        value: '$pendingCount',
                        color: const Color(0xFFC65B4E),
                      ),
                      StreamBuilder<List<AppUser>>(
                        stream: userService.getAllUsers(),
                        builder: (context, usersSnapshot) {
                          final users = usersSnapshot.data ?? [];

                          final customerCount = users.where((user) {
                            return user.role != 'admin';
                          }).length;

                          return _statCard(
                            icon: Icons.people_outline,
                            label: 'Customers',
                            value: '$customerCount',
                            color: AppColors.primaryBrown,
                          );
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  StreamBuilder<List<ProductModel>>(
                    stream: productService.getAllProductsForAdmin(),
                    builder: (context, productsSnapshot) {
                      final products = productsSnapshot.data ?? [];

                      final unavailable = products.where((product) {
                        return !product.isAvailable;
                      }).length;

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.creamBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.peach,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.breakfast_dining_outlined,
                                color: AppColors.primaryBrown,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${products.length} products on the menu',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkText,
                                ),
                              ),
                            ),
                            Text(
                              '$unavailable unavailable',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  _analyticsCard(context),

                  const SizedBox(height: 22),

                  Text(
                    'Recent orders',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (recentOrders.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.creamBorder),
                      ),
                      child: Text(
                        'No orders yet. New orders will show up here.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    )
                  else
                    ...recentOrders.map((order) {
                      return OrderCard(
                        order: order,
                        showCustomerName: true,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminOrderDetailsScreen(order: order),
                            ),
                          );
                        },
                      );
                    }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
