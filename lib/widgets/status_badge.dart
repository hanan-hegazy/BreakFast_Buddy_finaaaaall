import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';

// A small colored pill that shows an order status.
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  static String label(String status) {
    switch (status) {
      case 'preparing':
        return 'Preparing';
      case 'on_the_way':
        return 'On the way';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  static Color color(String status) {
    switch (status) {
      case 'preparing':
        return AppColors.honey;
      case 'on_the_way':
        return AppColors.orange;
      case 'delivered':
        return const Color(0xFF4E9A51);
      case 'cancelled':
        return const Color(0xFFC65B4E);
      default:
        return AppColors.secondaryMocha;
    }
  }

  static IconData icon(String status) {
    switch (status) {
      case 'preparing':
        return Icons.soup_kitchen_outlined;
      case 'on_the_way':
        return Icons.delivery_dining_outlined;
      case 'delivered':
        return Icons.check_circle_outline;
      case 'cancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.schedule;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = color(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeColor.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon(status), size: 14, color: badgeColor),
          const SizedBox(width: 5),
          Text(
            label(status),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}
