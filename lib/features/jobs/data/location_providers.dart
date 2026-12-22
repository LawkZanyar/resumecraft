import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import 'job_cache.dart';
import 'location/geocoding_service.dart';
import 'location/location_service.dart';

final locationServiceProvider = Provider<LocationService>((ref) => DeviceLocationService());

final geocodingServiceProvider = Provider<GeocodingService>(
  (ref) => GeocodingService(prefs: ref.watch(sharedPreferencesProvider)),
);

final jobCacheProvider = Provider<JobCache>(
  (ref) => JobCache(ref.watch(sharedPreferencesProvider)),
);

/// True when the device reports no network at all.
final isOfflineProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    final r = await Connectivity().checkConnectivity();
    return r.every((c) => c == ConnectivityResult.none);
  },
);
