import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../data/jobs_providers.dart';
import '../../domain/geo.dart';

class NearbyPreviewState {
  const NearbyPreviewState({this.radiusKm = 25, this.jobs = const AsyncLoading()});

  final double radiusKm;
  final AsyncValue<List<Job>> jobs;

  NearbyPreviewState copyWith({double? radiusKm, AsyncValue<List<Job>>? jobs}) =>
      NearbyPreviewState(radiusKm: radiusKm ?? this.radiusKm, jobs: jobs ?? this.jobs);
}

/// ViewModel of the nearby layout preview around the labeled sample
/// location. GPS and the real map arrive in Sprint 3.
class NearbyJobsViewModel extends Notifier<NearbyPreviewState> {
  @override
  NearbyPreviewState build() {
    Future.microtask(load);
    return const NearbyPreviewState();
  }

  void setRadius(double km) => state = state.copyWith(radiusKm: km);

  Future<void> load() async {
    state = state.copyWith(jobs: const AsyncLoading());
    final r = await ref
        .read(jobRepositoryProvider)
        .searchJobs(
          JobQuery(
            latitude: sampleCenter.latitude,
            longitude: sampleCenter.longitude,
            radiusKm: state.radiusKm,
            pageSize: 100,
          ),
        );
    if (!ref.mounted) return;
    state = state.copyWith(
      jobs: r.when(ok: (p) => AsyncData(p.jobs), err: (f) => AsyncError(f, StackTrace.current)),
    );
  }

  Future<void> widen() async {
    setRadius(math.min(200, state.radiusKm * 2));
    await load();
  }

  double distanceOf(Job j) =>
      distanceKm(sampleCenter.latitude, sampleCenter.longitude, j.latitude!, j.longitude!);
}

final nearbyJobsViewModelProvider =
    NotifierProvider.autoDispose<NearbyJobsViewModel, NearbyPreviewState>(NearbyJobsViewModel.new);
