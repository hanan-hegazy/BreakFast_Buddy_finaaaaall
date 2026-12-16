import 'dart:convert';

import 'package:image_picker/image_picker.dart';

// Lets the admin pick a picture from the phone gallery.
//
// The picture is shrunk and compressed on pick (800px, quality 60),
// then turned into a data URI string that fits easily inside a
// Firestore text field (documents allow up to 1 MB). This way the
// project does not need Firebase Storage at all.
class ImagePickService {
  final ImagePicker _picker = ImagePicker();

  // Warn the admin if the picked picture is bigger than this.
  static const double maxRecommendedKb = 700;

  // Returns the picture as "data:image/...;base64,....", or null when
  // the admin closes the gallery without picking.
  Future<String?> pickImageAsDataUri() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 60,
    );

    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final base64Text = base64Encode(bytes);
    final mimeType = picked.mimeType ?? 'image/jpeg';

    return 'data:$mimeType;base64,$base64Text';
  }

  // Approximate size of a data URI in kilobytes.
  static double sizeInKb(String dataUri) {
    return dataUri.length * 3 / 4 / 1024;
  }
}
