import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resumecraft/core/providers/core_providers.dart';
import 'package:resumecraft/features/jobs/data/jobs_providers.dart';
import 'package:resumecraft/features/jobs/data/location/geocoding_service.dart';
import 'package:resumecraft/features/jobs/data/location/location_service.dart';
import 'package:resumecraft/features/jobs/data/location_providers.dart';
import 'package:resumecraft/features/jobs/domain/geo.dart';
import 'package:resumecraft/features/jobs/presentation/viewmodels/job_search_view_model.dart';
import 'package:resumecraft/features/jobs/presentation/viewmodels/nearby_jobs_view_model.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_post_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_app.dart';

class FakeLocation implements LocationService {
  FakeLocation(this.result);
  final Result<GeoPoint> result;

  @override
  Future<Result<GeoPoint>> currentPosition() async => result;

  @override
  Future<bool> openLocationSettings() async => true;
}

/// A job repository that is down (for offline tests).
class DownRepository extends FakeJobRepository {
  DownRepository() : super(latency: Duration.zero);

  @override
  Future<Result<JobSearchPage>> searchJobs(JobQuery query) async =>
      const Result.err(Failure.network());
}

Future<ProviderContainer> container({
  JobRepository? repo,
  LocationService? location,
  bool offline = false,
  FakeJobPostRepository? posts,
}) async {
  final base = await baseOverrides();
  final c = ProviderContainer(
    overrides: [
      ...base,
      jobRepositoryProvider.overrideWithValue(repo ?? FakeJobRepository(latency: Duration.zero)),
      locationServiceProvider.overrideWithValue(
        location ?? FakeLocation(const Result.ok(GeoPoint(35.5613, 45.4373))),
      ),
      isOfflineProvider.overrideWithValue(() async => offline),
      // Only the sample job database here (no in-app posts with map pins).
      jobPostRepositoryProvider.overrideWithValue(
        posts ?? FakeJobPostRepository(seedSamples: false),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<NearbyState> settle(ProviderContainer c) async {
  c.read(nearbyControllerProvider);
  for (var i = 0; i < 20 && c.read(nearbyControllerProvider).loading; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return c.read(nearbyControllerProvider);
}

void main() {
  group('GeocodingService', () {
    test('caches lookups and identifies the app (Nominatim policy)', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final client = MockClient((req) async {
        calls++;
        expect(req.headers['User-Agent'], contains('ResumeCraftAI'));
        expect(req.url.host, 'nominatim.openstreetmap.org');
        if (req.url.queryParameters['q'] == 'Nowhere') return http.Response('[]', 200);
        return http.Response(
          jsonEncode([
            {'lat': '52.52', 'lon': '13.405', 'display_name': 'Berlin, Germany'},
          ]),
          200,
        );
      });
      final geo = GeocodingService(prefs: prefs, client: client, minInterval: Duration.zero);
      final p = await geo.geocodeCity('Berlin');
      expect(p!.latitude, 52.52);
      await geo.geocodeCity('berlin ');
      expect(calls, 1);
      expect(await geo.geocodeCity('Nowhere'), isNull);
      await geo.geocodeCity('Nowhere');
      expect(calls, 2);

      final located = await geo.locateJobs(const [
        Job(
          jobId: 'j',
          title: 'Dev',
          company: 'Acme',
          location: 'Berlin',
          source: JobSource.jooble,
        ),
      ]);
      expect(located.single.hasPosition, isTrue);
      expect(located.single.locationIsApproximate, isTrue);
      expect(calls, 2);
    });
  });

  group('NearbyController', () {
    test('lists jobs within the radius, nearest first', () async {
      final s = await settle(await container());
      expect(s.centerLabel, sampleCenterName);
      expect(s.jobs, isNotEmpty);
      expect(s.jobs.every((n) => n.distanceKm <= 25), isTrue);
      for (var i = 1; i < s.jobs.length; i++) {
        expect(s.jobs[i].distanceKm, greaterThanOrEqualTo(s.jobs[i - 1].distanceKm));
      }
    });

    test('offers to widen the search when few jobs are near', () async {
      final c = await container();
      await settle(c);
      // Duhok has only two sample jobs.
      await c
          .read(nearbyControllerProvider.notifier)
          .setCenter(const GeoPoint(36.8669, 42.9503), 'Duhok, Iraq');
      final s = c.read(nearbyControllerProvider);
      expect(s.jobs.length, lessThan(3));
      expect(s.shouldOfferWider, isTrue);
      expect(s.jobs.length, 2);
      expect(s.widerRadius, 50);
    });

    test('shows in-app job posts that have a map pin', () async {
      final posts = FakeJobPostRepository(seedSamples: false);
      final now = DateTime(2026, 12, 14);
      Job post(String id, {double? lat, double? lng}) => Job(
        jobId: id,
        title: 'Barista $id',
        company: 'Nova Tech HR',
        location: 'Erbil, Iraq',
        description: 'Coffee',
        source: JobSource.employer,
        employerId: 'emp',
        postedAt: now,
        latitude: lat,
        longitude: lng,
      );
      await posts.createPost(post('pinned', lat: 36.20, lng: 44.01));
      await posts.createPost(post('no-pin'));
      final s = await settle(await container(posts: posts));
      final ids = [for (final n in s.jobs) n.job.title];
      expect(ids, contains('Barista pinned'));
      expect(ids, isNot(contains('Barista no-pin')));
    });

    test('uses the device location when allowed', () async {
      final c = await container();
      await settle(c);
      expect(await c.read(nearbyControllerProvider.notifier).useMyLocation(), isNull);
      final s = c.read(nearbyControllerProvider);
      expect(s.isGps, isTrue);
      expect(s.jobs.every((n) => n.job.location.startsWith('Sulaymaniyah')), isTrue);
    });

    test('location services off: clear message, center unchanged', () async {
      final c = await container(
        location: FakeLocation(
          const Result.err(Failure.permission('Location services are turned off.')),
        ),
      );
      await settle(c);
      final msg = await c.read(nearbyControllerProvider.notifier).useMyLocation();
      expect(msg, contains('turned off'));
      expect(c.read(nearbyControllerProvider).isGps, isFalse);
    });

    test('offline: shows the last cached results with a notice', () async {
      SharedPreferences.setMockInitialValues({});
      // First run online fills the cache.
      final online = await container();
      await settle(online);
      final prefs = online.read(sharedPreferencesProvider);
      // Second run offline with the same preferences and a failing repository.
      final offline = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          jobRepositoryProvider.overrideWithValue(DownRepository()),
          isOfflineProvider.overrideWithValue(() async => true),
        ],
      );
      addTearDown(offline.dispose);
      final s = await settle(offline);
      expect(s.cachedAt, isNotNull);
      expect(s.notice, contains("You're offline"));
      expect(s.jobs, isNotEmpty);
    });
  });

  test('job search falls back to cached results offline', () async {
    final online = await container();
    final search = online.read(jobSearchProvider.notifier);
    await search.search(const JobQuery(keywords: 'designer'));
    final prefs = online.read(sharedPreferencesProvider);
    final offline = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jobRepositoryProvider.overrideWithValue(DownRepository()),
        isOfflineProvider.overrideWithValue(() async => true),
      ],
    );
    addTearDown(offline.dispose);
    await offline.read(jobSearchProvider.notifier).search(const JobQuery(keywords: 'designer'));
    final s = offline.read(jobSearchProvider);
    expect(s.error, isNull);
    expect(s.notice, contains("You're offline"));
    expect(s.jobs, isNotEmpty);
  });
}
