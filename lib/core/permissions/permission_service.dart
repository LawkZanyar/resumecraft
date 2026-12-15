import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

/// Device permissions the app asks for, each with a plain explanation.
enum AppPermission {
  camera(
    'Camera',
    Icons.photo_camera_outlined,
    'ResumeCraft uses the camera only when you scan a paper resume. Photos are read on your '
        'device and are not uploaded.',
  ),
  microphone(
    'Microphone',
    Icons.mic_none_rounded,
    'The microphone is used only while you record your background or an interview answer. '
        'Speech is turned into text so you can review it.',
  ),
  location(
    'Location',
    Icons.my_location_rounded,
    'Your approximate location is used only to show jobs near you. It is not stored in your '
        'account.',
  );

  const AppPermission(this.title, this.icon, this.rationale);
  final String title;
  final IconData icon;
  final String rationale;
}

enum PermissionStatus { granted, denied, permanentlyDenied, restricted }

/// Thin wrapper around permission_handler so screens can be tested.
abstract interface class PermissionService {
  Future<PermissionStatus> status(AppPermission p);
  Future<PermissionStatus> request(AppPermission p);
  Future<bool> openSettings();
}

class DevicePermissionService implements PermissionService {
  static ph.Permission _map(AppPermission p) => switch (p) {
    AppPermission.camera => ph.Permission.camera,
    AppPermission.microphone => ph.Permission.microphone,
    AppPermission.location => ph.Permission.locationWhenInUse,
  };

  static PermissionStatus _status(ph.PermissionStatus s) {
    if (s.isGranted || s.isLimited) return PermissionStatus.granted;
    if (s.isPermanentlyDenied) return PermissionStatus.permanentlyDenied;
    if (s.isRestricted) return PermissionStatus.restricted;
    return PermissionStatus.denied;
  }

  @override
  Future<PermissionStatus> status(AppPermission p) async => _status(await _map(p).status);

  @override
  Future<PermissionStatus> request(AppPermission p) async => _status(await _map(p).request());

  @override
  Future<bool> openSettings() => ph.openAppSettings();
}

final permissionServiceProvider = Provider<PermissionService>((ref) => DevicePermissionService());
