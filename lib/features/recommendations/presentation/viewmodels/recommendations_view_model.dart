import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../jobs/data/jobs_providers.dart';
import '../../../jobs/presentation/viewmodels/job_search_view_model.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';
import '../../data/recommendation_providers.dart';
import '../../domain/job_matcher.dart';

/// How many top jobs get an AI explanation.
const explainedCount = 3;

/// Job listings that can be recommended (sample database or the live API).
final recommendationListingsProvider = FutureProvider<List<Job>>((ref) async {
  final page = await ref.watch(jobRepositoryProvider).searchJobs(const JobQuery(pageSize: 50));
  return page.valueOrNull?.jobs ?? const [];
});

/// Listings plus open posts made in the app.
final recommendableJobsProvider = Provider<AsyncValue<List<Job>>>((ref) {
  final posts = ref.watch(openJobPostsProvider);
  final listings = ref.watch(recommendationListingsProvider);
  if (listings.isLoading && !listings.hasValue) return const AsyncLoading();
  return AsyncData([...?posts.value, ...?listings.value]);
});

/// The resume used for matching: the one the user picked, else the most
/// recently edited one.
class RecommendationResume extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? resumeId) => state = resumeId;
}

final recommendationResumeIdProvider = NotifierProvider<RecommendationResume, String?>(
  RecommendationResume.new,
);

final recommendationResumeProvider = Provider.autoDispose<Resume?>((ref) {
  final list = ref.watch(userResumesProvider).value ?? const <Resume>[];
  final id = ref.watch(recommendationResumeIdProvider);
  return list.where((r) => r.resumeId == id).firstOrNull ?? list.firstOrNull;
});

/// Ranked jobs for the chosen resume (rule-based, no AI). Views call this in
/// build: it watches the resume and the jobs and ranks them, best first.
/// (A derived provider here was refreshed while it was being created inside
/// a build, which Flutter does not allow.)
AsyncValue<List<JobMatch>> watchJobMatches(WidgetRef ref, {int? limit}) {
  final resume = ref.watch(recommendationResumeProvider);
  final jobs = ref.watch(recommendableJobsProvider);
  return jobs.whenData(
    (list) => resume == null
        ? const <JobMatch>[]
        : JobMatcher.rank(SeekerProfile.fromResume(resume), list, limit: limit),
  );
}

class ExplanationState {
  const ExplanationState({this.items = const {}, this.loading = false, this.error});

  /// By job id.
  final Map<String, MatchExplanation> items;
  final bool loading;
  final String? error;
}

/// ViewModel of the AI part of "Recommended for you": one request explains
/// the top 3 matches, cached per resume and day.
class RecommendationsViewModel extends Notifier<ExplanationState> {
  @override
  ExplanationState build() {
    final resume = ref.watch(recommendationResumeProvider);
    if (resume == null) return const ExplanationState();
    final cached = ref.read(explanationCacheProvider).load(resume.resumeId);
    return ExplanationState(
      items: {for (final e in cached ?? const <MatchExplanation>[]) e.jobId: e},
    );
  }

  bool get isSample => ref.read(aiServiceProvider).isSample;

  /// Asks the AI once for the top of [matches] (call after consent).
  Future<void> explainTop(List<JobMatch> matches) async {
    final resume = ref.read(recommendationResumeProvider);
    final top = matches.take(explainedCount).toList();
    if (resume == null || top.isEmpty || state.loading) return;
    state = ExplanationState(items: state.items, loading: true);
    final r = await ref.read(aiServiceProvider).explainMatches(resume, [
      for (final m in top) (job: m.job, matched: m.matched, missing: m.missing),
    ]);
    if (!ref.mounted) return;
    r.when(
      ok: (list) {
        ref.read(explanationCacheProvider).save(resume.resumeId, list).ignore();
        state = ExplanationState(items: {for (final e in list) e.jobId: e});
      },
      err: (f) => state = ExplanationState(items: state.items, error: f.message),
    );
  }
}

final recommendationsViewModelProvider =
    NotifierProvider.autoDispose<RecommendationsViewModel, ExplanationState>(
      RecommendationsViewModel.new,
    );

/// Employer side: the applicants of one job, best match first, scored with
/// the same matcher on the resume each person sent.
List<(JobApplication, JobMatch)> rankApplicants(Job job, List<JobApplication> apps) {
  final ranked = [
    for (final a in apps)
      (
        a,
        JobMatcher.match(
          a.resumeSnapshot == null
              ? SeekerProfile(skills: const {}, text: '')
              : SeekerProfile.fromResume(Resume.fromMap(a.resumeSnapshot!)),
          job,
        ),
      ),
  ]..sort((x, y) => y.$2.score.compareTo(x.$2.score));
  return ranked;
}
