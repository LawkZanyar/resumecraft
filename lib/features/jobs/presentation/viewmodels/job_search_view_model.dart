import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../data/jobs_providers.dart';

/// State of a job search: the query, the jobs loaded so far, and paging.
class JobSearchState {
  const JobSearchState({
    required this.query,
    this.jobs = const [],
    this.loading = false,
    this.hasMore = false,
    this.source,
    this.notice,
    this.error,
    this.totalCount,
  });

  final JobQuery query;
  final List<Job> jobs;
  final bool loading;
  final bool hasMore;
  final JobSource? source;
  final String? notice;
  final Failure? error;
  final int? totalCount;

  JobSearchState copyWith({
    JobQuery? query,
    List<Job>? jobs,
    bool? loading,
    bool? hasMore,
    JobSource? source,
    String? notice,
    Failure? error,
    int? totalCount,
  }) => JobSearchState(
    query: query ?? this.query,
    jobs: jobs ?? this.jobs,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    source: source ?? this.source,
    notice: notice ?? this.notice,
    error: error,
    totalCount: totalCount ?? this.totalCount,
  );
}

/// ViewModel of the job search: query, results and paging.
class JobSearchViewModel extends Notifier<JobSearchState> {
  @override
  JobSearchState build() {
    Future.microtask(() => search(const JobQuery()));
    return const JobSearchState(query: JobQuery(), loading: true);
  }

  Future<void> search(JobQuery query) async {
    state = JobSearchState(query: query.copyWith(page: 1), loading: true);
    await _load(query.copyWith(page: 1), append: false);
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    final next = state.query.copyWith(page: state.query.page + 1);
    state = state.copyWith(loading: true);
    await _load(next, append: true);
  }

  Future<void> _load(JobQuery q, {required bool append}) async {
    final result = await ref.read(jobRepositoryProvider).searchJobs(q);
    if (!ref.mounted) return;
    state = result.when(
      ok: (page) => state.copyWith(
        query: q,
        jobs: append ? [...state.jobs, ...page.jobs] : page.jobs,
        loading: false,
        hasMore: page.hasMore,
        source: page.source,
        notice: page.notice,
        totalCount: page.totalCount,
      ),
      err: (f) => state.copyWith(loading: false, error: f),
    );
  }
}

final jobSearchProvider = NotifierProvider<JobSearchViewModel, JobSearchState>(
  JobSearchViewModel.new,
);

/// Open jobs posted in the app by employers, live, newest first.
final openJobPostsProvider = StreamProvider<List<Job>>(
  (ref) => ref.watch(jobPostRepositoryProvider).watchOpenPosts(),
);
