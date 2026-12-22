import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/routes.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../applications/presentation/viewmodels/tracker_view_model.dart';
import '../../../auth/data/account_providers.dart';
import '../../../chat/presentation/viewmodels/chat_view_models.dart';
import '../../../interview/presentation/viewmodels/interview_view_model.dart';
import '../../../jobs/data/jobs_providers.dart';
import '../../../resume/domain/resume_completion.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';

/// One line in the Home "Recent activity" list.
class ActivityItem {
  const ActivityItem({
    required this.icon,
    required this.title,
    required this.when,
    required this.route,
  });

  final IconData icon;
  final String title;
  final DateTime when;
  final String route;
}

/// Latest activity across resumes, tracked jobs and interview practice.
final recentActivityProvider = Provider.autoDispose<AsyncValue<List<ActivityItem>>>((ref) {
  final resumes = ref.watch(userResumesProvider);
  final apps = ref.watch(applicationsProvider);
  final sessions = ref.watch(interviewSessionsProvider);
  if (resumes.isLoading && !resumes.hasValue) return const AsyncLoading();
  if (resumes.hasError) return AsyncError(resumes.error!, resumes.stackTrace!);
  final items = <ActivityItem>[
    for (final r in resumes.value ?? const <Resume>[])
      ActivityItem(
        icon: Icons.edit_note_rounded,
        title: 'Edited "${r.title}"',
        when: r.updatedAt,
        route: Routes.resumeEdit(r.resumeId),
      ),
    for (final a in apps.value ?? const <JobApplication>[])
      ActivityItem(
        icon: Icons.work_outline_rounded,
        title: '${a.status.label}: ${a.jobSnapshot.title} at ${a.jobSnapshot.company}',
        when: a.applicationDate ?? a.createdAt,
        route: Routes.applicationDetails(a.applicationId),
      ),
    for (final s in sessions.value ?? const <InterviewSession>[])
      ActivityItem(
        icon: Icons.record_voice_over_outlined,
        title:
            'Practiced a ${s.jobTitle} interview'
            '${s.overallScore == null ? '' : ' (score ${s.overallScore})'}',
        when: s.createdAt,
        route: '${Routes.interviewReport}?id=${s.sessionId}',
      ),
  ]..sort((a, b) => b.when.compareTo(a.when));
  return AsyncData(items.take(5).toList());
});

/// Recommendations for the most recent resume.
class HomeTips {
  const HomeTips({required this.tips, required this.fromAi, required this.isSampleAi});

  final List<String> tips;

  /// False when based on the completion checklist (no AI consent yet).
  final bool fromAi;
  final bool isSampleAi;
}

/// Uses the AI analysis when the user has agreed to AI processing,
/// otherwise the rule-based completion checklist. Cached per resume version.
final homeTipsProvider = FutureProvider.autoDispose<HomeTips?>((ref) async {
  final resume = ref.watch(latestResumeProvider).value;
  if (resume == null) return null;
  final consent = ref.watch(currentProfileProvider).value?.hasAiConsent ?? false;
  if (!consent) {
    final missing = ResumeCompletion(resume).missing;
    return HomeTips(
      tips: [for (final m in missing.take(3)) 'Add: $m'],
      fromAi: false,
      isSampleAi: false,
    );
  }
  final ai = ref.watch(aiServiceProvider);
  final result = await ai.analyzeResume(resume);
  final analysis = result.valueOrNull;
  if (analysis == null) return null;
  return HomeTips(
    tips: analysis.recommendations.take(3).toList(),
    fromAi: true,
    isSampleAi: ai.isSample,
  );
});

/// First name for the greeting.
final homeFirstNameProvider = Provider.autoDispose<String>((ref) {
  final name = ref.watch(currentProfileProvider).value?.fullName ?? '';
  return name.split(' ').first;
});

/// The three most recent applications, for the Home dashboard.
final homeRecentApplicationsProvider = Provider.autoDispose<AsyncValue<List<JobApplication>>>(
  (ref) => ref.watch(applicationsProvider).whenData((l) => l.take(3).toList()),
);

/// Open in-app job posts, newest first (personal matching arrives in Sprint 4).
final homeOpenPostsProvider = StreamProvider<List<Job>>(
  (ref) => ref.watch(jobPostRepositoryProvider).watchOpenPosts(),
);

/// Unread chat messages, for the Messages card.
final homeUnreadMessagesProvider = Provider.autoDispose<int>(
  (ref) => ref.watch(unreadMessagesProvider),
);

/// ViewModel of the job seeker's Home dashboard: greeting, resume status,
/// recent applications, jobs and AI tips.
class HomeViewModel extends Notifier<void> {
  @override
  void build() {}

  /// Pull to refresh: reload the AI tips and the job list.
  void refresh() {
    ref.invalidate(homeTipsProvider);
    ref.invalidate(homeOpenPostsProvider);
  }
}

final homeViewModelProvider = NotifierProvider<HomeViewModel, void>(HomeViewModel.new);
