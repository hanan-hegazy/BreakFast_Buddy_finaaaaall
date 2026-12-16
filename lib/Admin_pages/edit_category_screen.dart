import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/category_service.dart';
import 'package:breakfast_buddy/models/category_model.dart';

import 'category_form.dart';

class EditCategoryScreen extends StatelessWidget {
  final CategoryModel category;

  const EditCategoryScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    const CategoryService categoryService = CategoryService();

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
          'Edit Category',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryBrown,
          ),
        ),
      ),
      body: CategoryForm(
        category: category,
        onSave: (updated) => categoryService.updateCategory(updated),
      ),
    );
  }
}
