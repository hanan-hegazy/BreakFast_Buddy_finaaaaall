import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';

// Shows a product or category image no matter where it came from:
// - a normal link (https://...) loaded with Image.network
// - a picture picked from the gallery, stored as a data URI
//   (data:image/...;base64,...) loaded with Image.memory
class AppImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final IconData placeholderIcon;
  final double placeholderIconSize;

  const AppImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.placeholderIcon = Icons.breakfast_dining,
    this.placeholderIconSize = 42,
  });

  bool get _isDataUri => imageUrl.startsWith('data:image');

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return _buildPlaceholder();
    }

    if (_isDataUri) {
      try {
        final base64Part = imageUrl.substring(imageUrl.indexOf(',') + 1);
        final bytes = base64Decode(base64Part);

        return Image.memory(
          bytes,
          fit: fit,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) {
            return _buildPlaceholder();
          },
        );
      } catch (error) {
        return _buildPlaceholder();
      }
    }

    return Image.network(
      imageUrl,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) {
        return _buildPlaceholder();
      },
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.peachLight,
      child: Center(
        child: Icon(
          placeholderIcon,
          color: AppColors.secondaryText,
          size: placeholderIconSize,
        ),
      ),
    );
  }
}
