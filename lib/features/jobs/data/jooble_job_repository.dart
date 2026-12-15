import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../shared/domain/domain.dart';

/// Real job listings from Jooble, through our proxy (proxy/), which keeps the
/// API key on the server. Falls back to the labeled sample database when the
/// proxy fails or finds nothing, and says so in the page notice.
class JoobleJobRepository implements JobRepository {
  JoobleJobRepository({
    required this.proxyUrl,
    required this.fallback,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final String proxyUrl;

  /// Sample jobs and saved-job storage (Firestore or in-memory fake).
  final JobRepository fallback;
  final http.Client _client;
  final Duration timeout;

  /// Listings seen in this session, so details open without another request.
  final Map<String, Job> _seen = {};

  /// Maps one proxy result (already normalized by the proxy) to a [Job].
  static Job mapJob(Map<String, Object?> m) => Job(
    jobId: 'jooble-${m['id']}',
    title: (m['title'] as String?)?.trim() ?? 'Untitled job',
    company: (m['company'] as String?)?.trim().isNotEmpty ?? false
        ? (m['company']! as String).trim()
        : 'Company not listed',
    location: (m['location'] as String?)?.trim() ?? '',
    description: (m['snippet'] as String?)?.trim() ?? '',
    applicationUrl: (m['link'] as String?) ?? '',
    salary: (m['salary'] as String?)?.trim().isEmpty ?? true ? null : m['salary'] as String?,
    employmentType: (m['type'] as String?) ?? '',
    postedAt: DateTime.tryParse((m['updated'] as String?) ?? ''),
    source: JobSource.jooble,
    // Positions come later from city geocoding, so they are approximate.
    locationIsApproximate: true,
  );

  Future<JobSearchPage> _fallbackPage(JobQuery q, String reason) async {
    final page = (await fallback.searchJobs(q)).unwrap();
    return JobSearchPage(
      jobs: page.jobs,
      page: page.page,
      hasMore: page.hasMore,
      source: JobSource.sample,
      totalCount: page.totalCount,
      notice: '$reason Showing the sample job database instead (fictional companies).',
    );
  }

  @override
  Future<Result<JobSearchPage>> searchJobs(JobQuery query) => guard(() async {
    // A radius search around a point needs coordinates, which live
    // listings do not include; the sample database handles those.
    if (query.hasCenter && query.radiusKm != null && query.location.isEmpty) {
      return fallback.searchJobs(query).then((r) => r.unwrap());
    }
    try {
      final res = await _client
          .post(
            Uri.parse('$proxyUrl/search'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'keywords': [query.keywords, query.category].where((s) => s.isNotEmpty).join(' '),
              'location': query.location,
              'page': query.page,
              if (query.radiusKm != null) 'radius': query.radiusKm!.round(),
            }),
          )
          .timeout(timeout);
      if (res.statusCode != 200) {
        return _fallbackPage(query, 'Live listings are unavailable right now.');
      }
      final body = jsonDecode(res.body);
      if (body is! Map<String, Object?> || body['jobs'] is! List) {
        return _fallbackPage(query, 'Live listings returned an unexpected reply.');
      }
      final jobs = (body['jobs']! as List).whereType<Map<String, Object?>>().map(mapJob).toList();
      final total = (body['totalCount'] as num?)?.toInt() ?? jobs.length;
      if (jobs.isEmpty && query.page == 1) {
        return _fallbackPage(query, 'No live listings matched.');
      }
      for (final j in jobs) {
        _seen[j.jobId] = j;
      }
      return JobSearchPage(
        jobs: jobs,
        page: query.page,
        hasMore: query.page * query.pageSize < total && jobs.isNotEmpty,
        source: JobSource.jooble,
        totalCount: total,
        notice: 'Live listings from Jooble.',
      );
    } on TimeoutException {
      return _fallbackPage(query, 'Live listings took too long.');
    } on SocketException {
      return _fallbackPage(query, 'You appear to be offline.');
    } on http.ClientException {
      return _fallbackPage(query, 'Live listings could not be reached.');
    }
  });

  @override
  Future<Result<Job>> getJob(String jobId) async {
    final seen = _seen[jobId];
    if (seen != null) return Result.ok(seen);
    return fallback.getJob(jobId);
  }

  @override
  Stream<List<Job>> watchSavedJobs(String userId) => fallback.watchSavedJobs(userId);

  @override
  Future<Result<void>> saveJob(String userId, Job job) => fallback.saveJob(userId, job);

  @override
  Future<Result<void>> removeSavedJob(String userId, String jobId) =>
      fallback.removeSavedJob(userId, jobId);

  @override
  Future<Result<void>> deleteAllForUser(String userId) => fallback.deleteAllForUser(userId);
}
