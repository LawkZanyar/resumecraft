import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../data/avatar_service.dart';

/// The built-in preset avatars: an icon on a colour.
const avatarPresetStyles = <(IconData, Color)>[
  (Icons.person_rounded, Color(0xFF3F6FD8)),
  (Icons.rocket_launch_rounded, Color(0xFF7A4CD9)),
  (Icons.palette_rounded, Color(0xFFD9534C)),
  (Icons.code_rounded, Color(0xFF1E8E6E)),
  (Icons.business_center_rounded, Color(0xFFB7791F)),
  (Icons.school_rounded, Color(0xFF2B8FB3)),
];

/// A user's avatar: their photo, a preset, or their initials.
///
/// [image] is the profile's `profileImage` value (base64 JPEG or
/// `preset:N`). Employers' avatars double as the company logo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.image, this.radius = 28});

  final String name;
  final String? image;
  final double radius;

  static final _cache = <String, Uint8List>{};

  static Uint8List? _decode(String value) {
    if (value.length < 64) return null;
    return _cache.putIfAbsent(value, () {
      try {
        return base64Decode(value);
      } catch (_) {
        return Uint8List(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preset = AvatarPresets.indexOf(image);
    if (preset != null) {
      final (icon, color) = avatarPresetStyles[preset];
      return CircleAvatar(
        radius: radius,
        backgroundColor: color,
        child: Icon(icon, color: Colors.white, size: radius),
      );
    }
    final bytes = image == null ? null : _decode(image!);
    if (bytes != null && bytes.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        backgroundImage: MemoryImage(bytes),
        child: Semantics(label: 'Profile photo of $name'),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: Text(
        Formatters.initials(name),
        style: TextStyle(
          fontSize: radius * 0.7,
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
