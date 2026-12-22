import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../../../shared/domain/domain.dart';
import '../../domain/geo.dart';

/// The user's approximate position (GPS / network), requested only when the
/// user asks for nearby jobs. Permission is handled by the shared flow first.
abstract interface class LocationService {
  Future<Result<GeoPoint>> currentPosition();

  /// Opens the system location settings (for "location services are off").
  Future<bool> openLocationSettings();
}

class DeviceLocationService implements LocationService {
  @override
  Future<Result<GeoPoint>> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const Result.err(
          Failure(
            FailureKind.permission,
            'Location services are turned off. Turn them on, or search for a city instead.',
          ),
        );
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          // Approximate is enough to find nearby jobs and saves battery.
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return Result.ok(GeoPoint(p.latitude, p.longitude));
    } on TimeoutException {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return Result.ok(GeoPoint(last.latitude, last.longitude));
      return const Result.err(
        Failure.timeout('Your location could not be found. Try searching for a city.'),
      );
    } on PermissionDeniedException {
      return const Result.err(Failure.permission('Location access was denied.'));
    } catch (e) {
      return Result.err(
        Failure(FailureKind.unknown, 'Your location could not be found.', cause: e),
      );
    }
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
