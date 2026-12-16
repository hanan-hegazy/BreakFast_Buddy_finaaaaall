import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/models/category_model.dart';
import 'package:breakfast_buddy/widgets/custom_button.dart';
import 'package:breakfast_buddy/widgets/custom_field_label.dart';
import 'package:breakfast_buddy/widgets/custom_text_field.dart';
import 'package:breakfast_buddy/widgets/image_picker_field.dart';

// Shared form used by the add category and edit category screens.
class CategoryForm extends StatefulWidget {
  final CategoryModel? category;
  final Future<void> Function(CategoryModel category) onSave;

  const CategoryForm({super.key, this.category, required this.onSave});

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _badgeController;

  late String _imageUrl;
  late final TextEditingController _sortOrderController;

  bool _isActive = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final category = widget.category;

    _nameController = TextEditingController(text: category?.name ?? '');
    _descriptionController = TextEditingController(
      text: category?.description ?? '',
    );
    _imageUrl = category?.imageUrl ?? '';
    _badgeController = TextEditingController(text: category?.badge ?? '');
    _sortOrderController = TextEditingController(
      text: '${category?.sortOrder ?? 0}',
    );
    _isActive = category?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _badgeController.dispose();
    _sortOrderController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    final sortOrder = int.tryParse(_sortOrderController.text.trim()) ?? 0;

    setState(() {
      _isSaving = true;
    });

    final category = CategoryModel(
      id: widget.category?.id ?? '',
      name: _nameController.text,
      description: _descriptionController.text,
      imageUrl: _imageUrl,
      badge: _badgeController.text,
      isActive: _isActive,
      sortOrder: sortOrder,
    );

    try {
      await widget.onSave(category);

      if (!mounted) return;

      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the category.')),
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
            const CustomFieldLabel(text: 'Category name'),
            CustomTextField(
              controller: _nameController,
              hint: 'e.g. Bakery',
              icon: Icons.category_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter the category name';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Description'),
            CustomTextField(
              controller: _descriptionController,
              hint: 'Short description shown on the category card',
              icon: Icons.description_outlined,
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Category image'),
            ImagePickerField(
              initialValue: _imageUrl,
              onChanged: (value) {
                _imageUrl = value;
              },
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Badge (optional)'),
            CustomTextField(
              controller: _badgeController,
              hint: 'e.g. New, Popular',
              icon: Icons.sell_outlined,
            ),

            const SizedBox(height: 14),

            const CustomFieldLabel(text: 'Sort order'),
            CustomTextField(
              controller: _sortOrderController,
              hint: '1 shows first',
              icon: Icons.sort,
              keyboardType: TextInputType.number,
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
                  'Visible in the app',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
                value: _isActive,
                activeColor: AppColors.orange,
                onChanged: (value) {
                  setState(() {
                    _isActive = value;
                  });
                },
              ),
            ),

            const SizedBox(height: 22),

            CustomButton(
              text: _isSaving
                  ? 'Saving...'
                  : (widget.category == null
                        ? 'Add category'
                        : 'Save changes'),
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
