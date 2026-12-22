import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../../shared/domain/domain.dart';

/// Text read from one or more photographed pages.
class OcrResult {
  const OcrResult({required this.pages});

  final List<String> pages;

  String get text => pages.where((p) => p.trim().isNotEmpty).join('\n\n');

  int get wordCount => text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;

  /// Very little text usually means blur, glare or a photo that is too far away.
  bool get looksPoor => wordCount < 25;
}

/// On-device text recognition (English / Latin script only).
abstract interface class OcrService {
  Future<Result<OcrResult>> recognize(List<String> imagePaths);
}

class MlKitOcrService implements OcrService {
  @override
  Future<Result<OcrResult>> recognize(List<String> imagePaths) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final pages = <String>[];
      for (final path in imagePaths) {
        final r = await recognizer.processImage(InputImage.fromFilePath(path));
        pages.add(r.text);
      }
      return Result.ok(OcrResult(pages: pages));
    } catch (e) {
      return Result.err(
        Failure(FailureKind.unknown, 'The text could not be read from this photo.', cause: e),
      );
    } finally {
      await recognizer.close();
    }
  }
}

/// Picks existing photos (gallery). Separate so tests can replace it.
abstract interface class GalleryPicker {
  Future<List<String>> pickImages();
}

class DeviceGalleryPicker implements GalleryPicker {
  @override
  Future<List<String>> pickImages() async {
    final files = await ImagePicker().pickMultiImage(imageQuality: 95);
    return files.map((f) => f.path).toList();
  }
}
