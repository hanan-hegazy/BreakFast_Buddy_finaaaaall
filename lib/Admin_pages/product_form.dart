import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/category_service.dart';
import 'package:breakfast_buddy/models/category_model.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/widgets/custom_button.dart';
import 'package:breakfast_buddy/widgets/custom_field_label.dart';
import 'package:breakfast_buddy/widgets/custom_text_field.dart';
import 'package:breakfast_buddy/widgets/image_picker_field.dart';

// Shared form used by the add product and edit product screens.
class ProductForm extends StatefulWidget {
  final ProductModel? product;
  final Future<void> Function(ProductModel product) onSave;

  const ProductForm({super.key, this.product, required this.onSave});

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  final _formKey = GlobalKey<FormState>();
  final CategoryService _categoryService = const CategoryService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _subCategoryController;

  late String _imageUrl;

  String? _selectedCategoryId;
  bool _isAvailable = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    _nameController = TextEditingController(text: product?.name ?? '');
    _descriptionController = TextEditingController(
      text: product?.description ?? '',
    );
    _priceController = TextEditingController(
      text: product != null ? product.price.toStringAsFixed(0) : '',
    );
    _imageUrl = product?.imageUrl ?? '';
    _subCategoryController = TextEditingController(
      text: product?.subCategory ?? '',
    );
    _selectedCategoryId = product?.categoryId;
    _isAvailable = product?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _subCategoryController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a category.')),
      );
      return;
    }

    final price = double.tryParse(_priceController.text.trim());

    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid price.')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final product = ProductModel(
      id: widget.product?.id ?? '',
      name: _nameController.text,
      description: _descriptionController.text,
      price: price,
      imageUrl: _imageUrl,
      categoryId: _selectedCategoryId!,
      subCategory: _subCategoryController.text,
      isAvailable: _isAvailable,
    );

    try {
      await widget.onSave(product);

      if (!mounted) return;

      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the product.')),
      );

      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CustomFieldLabel(text: 'Product name'),
            CustomTextField(
              controller: _nameController,
              hint: 'e.g. Honey Croissant',
              icon: Icons.breakfast_dining_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter the product name';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Description'),
            CustomTextField(
              controller: _descriptionController,
              hint: 'Short description of the product',
              icon: Icons.description_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a description';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Price (EGP)'),
            CustomTextField(
              controller: _priceController,
              hint: 'e.g. 45',
              icon: Icons.payments_outlined,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter the price';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Product image'),
            ImagePickerField(
              initialValue: _imageUrl,
              onChanged: (value) {
                _imageUrl = value;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Category'),
            StreamBuilder<List<CategoryModel>>(
              stream: _categoryService.getAllCategoriesForAdmin(),
              builder: (context, snapshot) {
                final categories = snapshot.data ?? [];

                final selectedExists = categories.any((category) {
                  return category.id == _selectedCategoryId;
                });

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: AppColors.peachBorder),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selectedExists ? _selectedCategoryId : null,
                      isExpanded: true,
                      hint: Text(
                        'Choose a category',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: AppColors.mutedText,
                        ),
                      ),
                      icon: const Icon(
                        Icons.keyboard_arrow_down,
                        color: AppColors.primaryBrown,
                      ),
                      dropdownColor: AppColors.white,
                      items: categories.map((category) {
                        return DropdownMenuItem<String>(
                          value: category.id,
                          child: Text(
                            category.name,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              color: AppColors.darkText,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedCategoryId = value;
                        });
                      },
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Subcategory (optional)'),
            CustomTextField(
              controller: _subCategoryController,
              hint: 'e.g. Bakery, Hot drinks',
              icon: Icons.label_outline,
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: AppColors.peachBorder),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Available on the menu',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
                value: _isAvailable,
                activeColor: AppColors.orange,
                onChanged: (value) {
                  setState(() {
                    _isAvailable = value;
                  });
                },
              ),
            ),

            const SizedBox(height: 22),

            CustomButton(
              text: _isSaving
                  ? 'Saving...'
                  : (widget.product == null ? 'Add product' : 'Save changes'),
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
