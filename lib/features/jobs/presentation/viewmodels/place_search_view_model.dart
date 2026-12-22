import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/result.dart';
import '../../data/location/geocoding_service.dart';
import '../../data/location_providers.dart';
import '../../domain/geo.dart';

/// ViewModel of place search and GPS on the map screens (job pin, nearby
/// jobs): finds places by name, reads the current position and opens the
/// phone's location settings.
class PlaceSearchViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<Result<List<Place>>> search(String query) =>
      ref.read(geocodingServiceProvider).search(query.trim());

  Future<Result<GeoPoint>> currentPosition() => ref.read(locationServiceProvider).currentPosition();

  Future<bool> openLocationSettings() => ref.read(locationServiceProvider).openLocationSettings();
}

final placeSearchViewModelProvider = NotifierProvider<PlaceSearchViewModel, void>(
  PlaceSearchViewModel.new,
);
