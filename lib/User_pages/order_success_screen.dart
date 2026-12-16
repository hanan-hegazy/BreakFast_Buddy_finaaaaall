import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/User_pages/customer_main_screen.dart';

class OrderSuccessScreen extends StatelessWidget {
  final String orderId;
  final String? paymentMethod;
  final String? transactionId;
  final bool isTestPayment;

  const OrderSuccessScreen({
    super.key,
    required this.orderId,
    this.paymentMethod,
    this.transactionId,
    this.isTestPayment = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: const BoxDecoration(
                  color: AppColors.peach,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  size: 85,
                  color: AppColors.orange,
                ),
              ),

              const SizedBox(height: 30),

              Text(
                'Order Placed Successfully!',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkText,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Your breakfast order has been received. '
                'We will prepare it for you.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  height: 1.7,
                  color: AppColors.secondaryText,
                ),
              ),

              const SizedBox(height: 25),

              Text(
                'Order ID',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppColors.secondaryText,
                ),
              ),

              const SizedBox(height: 6),

              SelectableText(
                orderId,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBrown,
                ),
              ),

              if (transactionId != null && transactionId!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  isTestPayment
                      ? 'Paymob Test Transaction ID'
                      : 'Paymob Transaction ID',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  transactionId!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],

              if (paymentMethod != null && paymentMethod!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  isTestPayment
                      ? '$paymentMethod (Paymob Test Mode)'
                      : paymentMethod!,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],

              const SizedBox(height: 35),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CustomerMainScreen(),
                      ),
                      (route) => false,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: Text(
                    'Back to Home',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
