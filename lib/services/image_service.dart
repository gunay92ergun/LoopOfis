import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class ImageService {
  static final ImagePicker _picker = ImagePicker();

  /// Pick an image from gallery or camera
  static Future<XFile?> pickImage(ImageSource source) async {
    try {
      return await _picker.pickImage(
        source: source,
        imageQuality: 100, // We handle compression manually via WebP encoding
      );
    } catch (e) {
      print("Error picking image: $e");
      return null;
    }
  }

  /// Decodes, resizes, and encodes an image file to JPEG format.
  /// Returns the compressed JPEG bytes.
  static Future<Uint8List?> compressImageToJpg(
    XFile file, {
    int quality = 75,
    int maxDimension = 1080,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      
      // Decode image
      final decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) {
        print("Could not decode image (format might be invalid)");
        return null;
      }

      // Resize if dimensions exceed maxDimension
      img.Image resizedImage = decodedImage;
      if (decodedImage.width > maxDimension || decodedImage.height > maxDimension) {
        if (decodedImage.width > decodedImage.height) {
          resizedImage = img.copyResize(decodedImage, width: maxDimension);
        } else {
          resizedImage = img.copyResize(decodedImage, height: maxDimension);
        }
      }

      // Encode image to JPEG
      final jpgBytes = img.encodeJpg(resizedImage, quality: quality);
      return Uint8List.fromList(jpgBytes);
    } catch (e) {
      print("Error compressing image: $e");
      return null;
    }
  }
}
