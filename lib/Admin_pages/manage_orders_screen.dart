import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/order_service.dart';
import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/widgets/empty_state_widget.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';
import 'package:breakfast_buddy/widgets/order_card.dart';

import 'admin_order_details_screen.dart';

class ManageOrdersScreen extends StatefulWidget {
  const ManageOrdersScreen({super.key});

  @override
  State<ManageOrdersScreen> createState() => _ManageOrdersScreenState();
}

class _ManageOrdersScreenState extends State<ManageOrdersScreen> {
  final OrderService _orderService = OrderService();

  String _selectedStatus = 'all';

  Widget _filterChip(String value, String label) {
    final isSelected = _selectedStatus == value;

    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) {
          setState(() {
            _selectedStatus = value;
          });
        },
        backgroundColor: AppColors.white,
        selectedColor: AppColors.orange,
        side: BorderSide(
          color: isSelected ? AppColors.orange : AppColors.peachBorder,
        ),
        labelStyle: TextStyle(
          color: isSelected ? AppColors.white : AppColors.secondaryText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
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
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                'Manage Orders',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),

            SizedBox(
              height: 43,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _filterChip('all', 'All'),
                  _filterChip('pending', 'Pending'),
                  _filterChip('preparing', 'Preparing'),
                  _filterChip('on_the_way', 'On the way'),
                  _filterChip('delivered', 'Delivered'),
                  _filterChip('cancelled', 'Cancelled'),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Expanded(
              child: StreamBuilder<List<OrderModel>>(
                stream: _orderService.getAllOrders(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingWidget(message: 'Loading orders...');
                  }

                  if (snapshot.hasError) {
                    return const EmptyStateWidget(
                      icon: Icons.receipt_long_outlined,
                      title: 'Could not load orders',
                      message: 'Please check your connection and try again.',
                    );
                  }

                  final orders = snapshot.data ?? [];

                  final filtered = _selectedStatus == 'all'
                      ? orders
                      : orders.where((order) {
                          return order.status == _selectedStatus;
                        }).toList();

                  if (filtered.isEmpty) {
                    return EmptyStateWidget(
                      icon: Icons.receipt_long_outlined,
                      title: 'No orders here',
                      message: _selectedStatus == 'all'
                          ? 'New customer orders will show up here.'
                          : 'No orders with this status right now.',
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final order = filtered[index];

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
