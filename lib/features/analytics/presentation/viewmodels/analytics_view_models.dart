import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../applications/presentation/viewmodels/tracker_view_model.dart';
import '../../../employer/presentation/viewmodels/employer_view_models.dart';
import '../../domain/analytics.dart';

/// ViewModel of the job seeker's statistics: live from the tracker.
class SeekerAnalyticsViewModel extends Notifier<AsyncValue<SeekerAnalytics>> {
  @override
  AsyncValue<SeekerAnalytics> build() {
    final now = ref.watch(clockProvider)();
    return ref.watch(applicationsProvider).whenData((l) => SeekerAnalytics.from(l, now));
  }
}

final seekerAnalyticsViewModelProvider =
    NotifierProvider.autoDispose<SeekerAnalyticsViewModel, AsyncValue<SeekerAnalytics>>(
      SeekerAnalyticsViewModel.new,
    );

/// ViewModel of the employer's statistics: live from their posts and
/// applicants. autoDispose like the employer providers it reads.
class EmployerAnalyticsViewModel extends Notifier<AsyncValue<EmployerAnalytics>> {
  @override
  AsyncValue<EmployerAnalytics> build() {
    final posts = ref.watch(employerPostsProvider);
    final apps = ref.watch(employerApplicationsProvider);
    final now = ref.watch(clockProvider)();
    if (!posts.hasValue || !apps.hasValue) {
      return posts.hasError || apps.hasError
          ? AsyncError(posts.error ?? apps.error!, posts.stackTrace ?? apps.stackTrace!)
          : const AsyncLoading();
    }
    return AsyncData(EmployerAnalytics.from(posts.requireValue, apps.requireValue, now));
  }

  void refresh() {
    ref.invalidate(employerPostsProvider);
    ref.invalidate(employerApplicationsProvider);
  }
}

final employerAnalyticsViewModelProvider =
    NotifierProvider.autoDispose<EmployerAnalyticsViewModel, AsyncValue<EmployerAnalytics>>(
      EmployerAnalyticsViewModel.new,
    );
