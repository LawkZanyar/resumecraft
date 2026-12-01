import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'avatar_service.dart';

/// Camera and gallery access for avatars; tests override it.
final photoPickerProvider = Provider<PhotoPicker>((ref) => DevicePhotoPicker());

final avatarServiceProvider = Provider<AvatarService>(
  (ref) => AvatarService(ref.watch(photoPickerProvider)),
);
