import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/image_pick_service.dart';
import 'package:breakfast_buddy/widgets/app_image.dart';
import 'package:breakfast_buddy/widgets/custom_text_field.dart';

// One field that covers both ways to add a picture:
// 1) pick it from the phone gallery (saved inside the Firestore
//    document as a small data URI, no paid Storage needed)
// 2) paste an image link
class ImagePickerField extends StatefulWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;

  const ImagePickerField({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  @override
  State<ImagePickerField> createState() => _ImagePickerFieldState();
}

class _ImagePickerFieldState extends State<ImagePickerField> {
  final ImagePickService _pickService = ImagePickService();
  late final TextEditingController _urlController;

  // Data URI of a picture picked from the gallery ('' when none).
  String _pickedImage = '';
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();

    if (widget.initialValue.startsWith('data:image')) {
      _pickedImage = widget.initialValue;
      _urlController = TextEditingController();
    } else {
      _urlController = TextEditingController(text: widget.initialValue);
    }

    _urlController.addListener(() {
      if (_pickedImage.isEmpty) {
        widget.onChanged(_urlController.text.trim());
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  String get _previewImage {
    return _pickedImage.isNotEmpty
        ? _pickedImage
        : _urlController.text.trim();
  }

  Future<void> _pickFromGallery() async {
    if (_isPicking) return;

    setState(() {
      _isPicking = true;
    });

    try {
      final dataUri = await _pickService.pickImageAsDataUri();

      if (dataUri == null || !mounted) return;

      final sizeKb = ImagePickService.sizeInKb(dataUri);

      if (sizeKb > ImagePickService.maxRecommendedKb) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This picture is too large. Please pick a smaller one.',
            ),
          ),
        );
        return;
      }

      setState(() {
        _pickedImage = dataUri;
      });

      widget.onChanged(dataUri);
    } finally {
      if (mounted) {
        setState(() {
          _isPicking = false;
        });
      }
    }
  }

  void _clearPickedImage() {
    setState(() {
      _pickedImage = '';
    });
    widget.onChanged(_urlController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_previewImage.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: AppImage(imageUrl: _previewImage),
            ),
          ),
          const SizedBox(height: 10),
        ],

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isPicking ? null : _pickFromGallery,
                icon: Icon(
                  _isPicking
                      ? Icons.hourglass_top
                      : Icons.photo_library_outlined,
                  size: 18,
                ),
                label: Text(
                  _pickedImage.isEmpty
                      ? 'Pick from gallery'
                      : 'Change picture',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBrown,
                  backgroundColor: AppColors.white,
                  side: const BorderSide(color: AppColors.peachBorder),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),
            if (_pickedImage.isNotEmpty) ...[
              const SizedBox(width: 6),
              IconButton(
                onPressed: _clearPickedImage,
                icon: const Icon(
                  Icons.close,
                  color: AppColors.secondaryText,
                ),
                tooltip: 'Remove picked picture',
              ),
            ],
          ],
        ),

        if (_pickedImage.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Picked from your gallery',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppColors.secondaryText,
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          CustomTextField(
            controller: _urlController,
            hint: '...or paste an image link (https://...)',
            icon: Icons.link,
            keyboardType: TextInputType.url,
          ),
        ],
      ],
    );
  }
}
