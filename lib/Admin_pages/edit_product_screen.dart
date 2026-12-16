import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';

import 'product_form.dart';

class EditProductScreen extends StatelessWidget {
  final ProductModel product;

  const EditProductScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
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
          'Edit Product',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryBrown,
          ),
        ),
      ),
      body: ProductForm(
        product: product,
        onSave: (updated) => productService.updateProduct(updated),
      ),
    );
  }
}
