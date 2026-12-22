import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../shared/domain/domain.dart';
import '../../data/jobs_providers.dart';
import '../../data/location_providers.dart';
import '../../domain/geo.dart';

/// A job with its distance from the search center.
class NearbyJob {
  const NearbyJob(this.job, this.distanceKm);
  final Job job;
  final double distanceKm;
}

class NearbyState {
  const NearbyState({
    required this.center,
    required this.centerLabel,
    this.isGps = false,
    this.radiusKm = 25,
    this.jobs = const [],
    this.loading = false,
    this.error,
    this.notice,
    this.cachedAt,
  });

  final GeoPoint center;
  final String centerLabel;

  /// True when the center is the user's own (approximate) position.
  final bool isGps;
  final double radiusKm;
  final List<NearbyJob> jobs;
  final bool loading;
  final Failure? error;
  final String? notice;

  /// Set when showing cached results because the device is offline.
  final DateTime? cachedAt;

  /// Few results: offer to widen the search (Task 3.8).
  bool get shouldOfferWider =>
      !loading && error == null && jobs.length < 3 && radiusKm < maxRadiusKm;

  double get widerRadius => (radiusKm * 2).clamp(radiusKm, maxRadiusKm).toDouble();

  static const maxRadiusKm = 500.0;

  NearbyState copyWith({
    GeoPoint? center,
    String? centerLabel,
    bool? isGps,
    double? radiusKm,
    List<NearbyJob>? jobs,
    bool? loading,
    Failure? error,
    String? notice,
    DateTime? cachedAt,
  }) => NearbyState(
    center: center ?? this.center,
    centerLabel: centerLabel ?? this.centerLabel,
    isGps: isGps ?? this.isGps,
    radiusKm: radiusKm ?? this.radiusKm,
    jobs: jobs ?? this.jobs,
    loading: loading ?? this.loading,
    error: error,
    notice: notice,
    cachedAt: cachedAt,
  );
}

/// Nearby jobs around the GPS position or a searched place.
/// ViewModel of the nearby jobs map and list.
class NearbyJobsViewModel extends Notifier<NearbyState> {
  static const _cacheSlot = 'nearby';

  @override
  NearbyState build() {
    Future.microtask(load);
    return const NearbyState(center: sampleCenter, centerLabel: sampleCenterName, loading: true);
  }

  String get _label => '${state.centerLabel} · ${state.radiusKm.round()} km';

  Future<void> load() async {
    state = state.copyWith(loading: true);
    final c = state.center;
    final repo = ref.read(jobRepositoryProvider);
    final query = JobQuery(
      latitude: c.latitude,
      longitude: c.longitude,
      radiusKm: state.radiusKm,
      pageSize: 100,
    );
    final result = await repo.searchJobs(query);
    if (!ref.mounted) return;
    final page = result.valueOrNull;
    if (page == null) {
      await _showCacheOr(result.failureOrNull!);
      return;
    }
    var jobs = page.jobs;
    var notice = page.notice;
    // Live listings around a named place: geocode their cities (approximate).
    if (AppConfig.jobProxyUrl.isNotEmpty && !state.centerLabel.contains('Sample')) {
      final live = await repo.searchJobs(
        JobQuery(
          location: state.centerLabel.split(',').first,
          radiusKm: state.radiusKm,
          pageSize: 50,
        ),
      );
      if (live.valueOrNull?.source == JobSource.jooble) {
        jobs = [
          ...jobs,
          ...await ref.read(geocodingServiceProvider).locateJobs(live.valueOrNull!.jobs),
        ];
        notice = 'Live listings are placed at approximate city positions.';
      }
    }
    // Jobs posted in the app with a map pin (exact positions).
    jobs = [...jobs, ...await _pinnedPosts()];
    if (!ref.mounted) return;
    final within =
        [
            for (final j in jobs)
              if (j.hasPosition)
                NearbyJob(j, distanceKm(c.latitude, c.longitude, j.latitude!, j.longitude!)),
          ].where((n) => n.distanceKm <= state.radiusKm).toList()
          ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    await ref.read(jobCacheProvider).save(_cacheSlot, [for (final n in within) n.job], _label);
    state = state.copyWith(loading: false, jobs: within, notice: notice);
  }

  Future<List<Job>> _pinnedPosts() async {
    try {
      final posts = await ref
          .read(jobPostRepositoryProvider)
          .watchOpenPosts()
          .first
          .timeout(const Duration(seconds: 5));
      return [
        for (final p in posts)
          if (p.hasPosition) p,
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _showCacheOr(Failure f) async {
    final offline = await ref.read(isOfflineProvider)();
    final cached = ref.read(jobCacheProvider).load(_cacheSlot);
    if (offline && cached != null) {
      final c = state.center;
      state = state.copyWith(
        loading: false,
        cachedAt: cached.savedAt,
        notice: "You're offline. Showing your last results (${cached.label}).",
        jobs: [
          for (final j in cached.jobs)
            if (j.hasPosition)
              NearbyJob(j, distanceKm(c.latitude, c.longitude, j.latitude!, j.longitude!)),
        ],
      );
    } else {
      state = state.copyWith(
        loading: false,
        error: offline
            ? const Failure.offline('You are offline and there are no saved results yet.')
            : f,
      );
    }
  }

  Future<void> setRadius(double km) async {
    state = state.copyWith(radiusKm: km);
    await load();
  }

  Future<void> setCenter(GeoPoint p, String label, {bool gps = false}) async {
    state = state.copyWith(center: p, centerLabel: label, isGps: gps);
    await load();
  }

  /// Uses the device position. Returns an error message, or null on success.
  Future<String?> useMyLocation() async {
    final r = await ref.read(locationServiceProvider).currentPosition();
    return r.when(
      ok: (p) async {
        await setCenter(p, 'Your location (approximate)', gps: true);
        return null;
      },
      err: (f) async => f.message,
    );
  }
}

final nearbyControllerProvider = NotifierProvider<NearbyJobsViewModel, NearbyState>(
  NearbyJobsViewModel.new,
);
