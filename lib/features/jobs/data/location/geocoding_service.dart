import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../shared/domain/domain.dart';
import '../../domain/geo.dart';

/// A named place returned by a location search.
class Place {
  const Place({required this.name, required this.point});

  final String name;
  final GeoPoint point;
}

/// City-level geocoding with OpenStreetMap Nominatim.
///
/// Follows the Nominatim usage policy: an identifying User-Agent, at most one
/// request per second, and results cached on the device so the same city is
/// never looked up twice. Positions are approximate (city centre).
class GeocodingService {
  GeocodingService({
    required SharedPreferences prefs,
    http.Client? client,
    this.minInterval = const Duration(seconds: 1),
  }) : _prefs = prefs,
       _client = client ?? http.Client();

  static const _cacheKey = 'geocode_cache_v1';
  static const _endpoint = 'https://nominatim.openstreetmap.org/search';
  static const userAgent = 'ResumeCraftAI/1.0 (university student project; mobile app)';

  final SharedPreferences _prefs;
  final http.Client _client;
  final Duration minInterval;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  Map<String, Object?> _cache() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return {};
    final v = jsonDecode(raw);
    return v is Map<String, Object?> ? v : {};
  }

  Future<void> _store(String key, Object? value) async {
    final c = _cache()..[key] = value;
    await _prefs.setString(_cacheKey, jsonEncode(c));
  }

  static String _key(String q) => q.trim().toLowerCase();

  Future<void> _throttle() async {
    final wait = minInterval - DateTime.now().difference(_last);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _last = DateTime.now();
  }

  Future<List<Place>> _query(String q, int limit) async {
    await _throttle();
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {'q': q, 'format': 'jsonv2', 'limit': '$limit', 'accept-language': 'en'},
    );
    final res = await _client
        .get(uri, headers: {'User-Agent': userAgent, 'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw const Failure.network('Location search is unavailable right now.');
    }
    final body = jsonDecode(res.body);
    if (body is! List) return const [];
    return [
      for (final r in body.whereType<Map<String, Object?>>())
        if (double.tryParse('${r['lat']}') != null && double.tryParse('${r['lon']}') != null)
          Place(
            name: '${r['display_name'] ?? q}',
            point: GeoPoint(double.parse('${r['lat']}'), double.parse('${r['lon']}')),
          ),
    ];
  }

  /// Approximate position of a city name, from cache when possible.
  /// Returns null when the place is unknown (also cached).
  Future<GeoPoint?> geocodeCity(String city) async {
    final key = _key(city);
    if (key.isEmpty) return null;
    final cache = _cache();
    if (cache.containsKey(key)) {
      final v = cache[key];
      return v is List && v.length == 2
          ? GeoPoint((v[0]! as num).toDouble(), (v[1]! as num).toDouble())
          : null;
    }
    final results = await _query(city, 1);
    final p = results.firstOrNull?.point;
    await _store(key, p == null ? null : [p.latitude, p.longitude]);
    return p;
  }

  /// Manual location search: up to five matching places.
  Future<Result<List<Place>>> search(String query) => guard(
    () => _query(query, 5),
    onError: (e) => e is Failure ? e : const Failure.offline('Location search needs a connection.'),
  );

  /// Adds approximate positions to jobs that have none (live listings).
  Future<List<Job>> locateJobs(List<Job> jobs) async {
    final out = <Job>[];
    for (final j in jobs) {
      if (j.hasPosition || j.location.trim().isEmpty) {
        out.add(j);
        continue;
      }
      try {
        final p = await geocodeCity(j.location);
        out.add(
          p == null
              ? j
              : j.copyWith(
                  latitude: p.latitude,
                  longitude: p.longitude,
                  locationIsApproximate: true,
                ),
        );
      } catch (_) {
        out.add(j); // offline: keep the listing without a map position
      }
    }
    return out;
  }
}
