import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../../shared/domain/domain.dart';

/// Where a new avatar photo comes from.
enum AvatarSource { camera, gallery }

/// Picks a photo from the camera or the gallery. Behind an interface so
/// tests can provide bytes without the platform picker.
abstract interface class PhotoPicker {
  /// The chosen photo's bytes, or null when the user cancelled.
  Future<Uint8List?> pick(AvatarSource source);
}

class DevicePhotoPicker implements PhotoPicker {
  @override
  Future<Uint8List?> pick(AvatarSource source) async {
    final file = await ImagePicker().pickImage(
      source: source == AvatarSource.camera ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    return file?.readAsBytes();
  }
}

/// Built-in avatars, stored as `preset:<index>` instead of a photo.
abstract final class AvatarPresets {
  static const count = 6;
  static const prefix = 'preset:';

  static String id(int index) => '$prefix$index';

  /// The preset index of [value], or null when it is a photo or empty.
  static int? indexOf(String? value) {
    if (value == null || !value.startsWith(prefix)) return null;
    final i = int.tryParse(value.substring(prefix.length));
    return i != null && i >= 0 && i < count ? i : null;
  }
}

/// Turns a photo into a small square avatar that fits in the user document:
/// crop the centre square, resize, and lower the JPEG quality until the
/// file is at most [maxBytes]. Firebase Storage is not used (it needs a
/// paid plan on new projects), so the avatar is stored as base64 text.
class AvatarService {
  AvatarService(this._picker, {this.maxBytes = 100 * 1024, this.size = 320});

  final PhotoPicker _picker;
  final int maxBytes;
  final int size;

  /// Picks and processes a photo. Ok(null) means the user cancelled.
  Future<Result<String?>> pickAvatar(AvatarSource source) async {
    try {
      final bytes = await _picker.pick(source);
      if (bytes == null) return const Result.ok(null);
      return process(bytes);
    } catch (e) {
      return Result.err(
        Failure(FailureKind.unknown, 'Could not open the camera or gallery.', cause: e),
      );
    }
  }

  /// Square crop + resize + compress, returned as base64. Pure: no platform.
  Result<String> process(Uint8List bytes) {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null; // Some decoders throw on random bytes instead of returning null.
    }
    if (decoded == null) {
      return const Result.err(Failure.validation('That file is not a photo the app can read.'));
    }
    final oriented = img.bakeOrientation(decoded);
    final side = oriented.width < oriented.height ? oriented.width : oriented.height;
    final square = img.copyCrop(
      oriented,
      x: (oriented.width - side) ~/ 2,
      y: (oriented.height - side) ~/ 2,
      width: side,
      height: side,
    );
    var current = side > size ? img.copyResize(square, width: size, height: size) : square;
    for (var quality = 85; ; quality -= 10) {
      final jpg = img.encodeJpg(current, quality: quality);
      if (jpg.length <= maxBytes) return Result.ok(base64Encode(jpg));
      if (quality <= 25) {
        // Still too big: shrink the picture and try again.
        if (current.width <= 96) {
          return const Result.err(Failure.validation('That photo could not be made small enough.'));
        }
        current = img.copyResize(current, width: current.width * 3 ~/ 4);
        quality = 95;
      }
    }
  }
}
