import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ocr_service.dart';

/// On-device text recognition (ML Kit) and the gallery picker. Tests replace
/// both with fakes.
final ocrServiceProvider = Provider<OcrService>((ref) => MlKitOcrService());
final galleryPickerProvider = Provider<GalleryPicker>((ref) => DeviceGalleryPicker());
