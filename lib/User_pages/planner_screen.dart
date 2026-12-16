import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/planner_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

// Choose Breakfast screen: the weekly breakfast planner.
// The customer picks breakfast products for each day of the week and
// the plan is saved in Firestore.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final PlannerService _plannerService = PlannerService();
  final ProductService _productService = const ProductService();

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Opens a bottom sheet with all products so the customer can pick
  // the breakfast for one day.
  Future<void> _chooseProductsForDay(
    String day,
    List<String> currentNames,
  ) async {
    final selected = Set<String>.from(currentNames);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.75,
              minChildSize: 0.5,
              maxChildSize: 0.92,
              builder: (sheetContext, scrollController) {
                return Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.peachBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        "Choose $day's breakfast",
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBrown,
                        ),
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<List<ProductModel>>(
                        stream: _productService.getAllAvailableProducts(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const LoadingWidget();
                          }

                          final products = snapshot.data ?? [];

                          if (products.isEmpty) {
                            return const Center(
                              child: Text(
                                'No products available yet.',
                                style: TextStyle(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            );
                          }

                          return ListView.builder(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            itemCount: products.length,
                            itemBuilder: (context, index) {
                              final product = products[index];
                              final isSelected = selected.contains(
                                product.name,
                              );

                              return Container(
                                margin: const EdgeInsets.only(bottom: 9),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.orange
                                        : AppColors.creamBorder,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: CheckboxListTile(
                                  value: isSelected,
                                  activeColor: AppColors.orange,
                                  title: Text(
                                    product.name,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${product.price.toStringAsFixed(0)} EGP',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                  onChanged: (checked) {
                                    setSheetState(() {
                                      if (checked == true) {
                                        selected.add(product.name);
                                      } else {
                                        selected.remove(product.name);
                                      }
                                    });
                                  },
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(sheetContext, true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          child: const Text(
                            'Save day',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    if (saved == true) {
      try {
        await _plannerService.saveDay(day, selected.toList());

        if (!mounted) return;

        _showMessage('$day saved');
      } catch (error) {
        if (!mounted) return;

        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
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
                'Weekly Planner',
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
                'Choose your breakfast for each day of the week.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppColors.secondaryText,
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<Map<String, List<String>>>(
                stream: _plannerService.getPlan(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingWidget(message: 'Loading your plan...');
                  }

                  final plan = snapshot.data ?? {};

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: PlannerService.weekDays.length,
                    itemBuilder: (context, index) {
                      final day = PlannerService.weekDays[index];
                      final products = plan[day] ?? [];

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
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
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: AppColors.peach,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Text(
                                  day.substring(0, 3),
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryBrown,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(width: 13),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    day,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    products.isEmpty
                                        ? 'No breakfast chosen yet'
                                        : products.join(' • '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      height: 1.5,
                                      color: products.isEmpty
                                          ? AppColors.mutedText
                                          : AppColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            TextButton(
                              onPressed: () {
                                _chooseProductsForDay(day, products);
                              },
                              child: Text(
                                products.isEmpty ? 'Choose' : 'Edit',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange,
                                ),
                              ),
                            ),
                          ],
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
