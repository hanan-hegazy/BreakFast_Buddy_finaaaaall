import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/widgets/status_badge.dart';

// One order in a list. Used by the customer order history and by the
// admin manage orders screen.
class OrderCard extends StatelessWidget {
  final OrderModel order;
  final bool showCustomerName;
  final VoidCallback? onTap;

  const OrderCard({
    super.key,
    required this.order,
    this.showCustomerName = false,
    this.onTap,
  });

  String _formatDate(DateTime? date) {
    if (date == null) return '';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]}, $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final shortId = order.id.length > 6 ? order.id.substring(0, 6) : order.id;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order #$shortId',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                ),
                StatusBadge(status: order.status),
              ],
            ),

            const SizedBox(height: 8),

            if (showCustomerName)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  order.customerName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
              ),

            Text(
              '${order.itemCount} items • ${_formatDate(order.createdAt)}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppColors.secondaryText,
              ),
            ),

            const SizedBox(height: 10),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  order.paymentMethod,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.mutedText,
                  ),
                ),
                Text(
                  '${order.total.toStringAsFixed(0)} EGP',
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
