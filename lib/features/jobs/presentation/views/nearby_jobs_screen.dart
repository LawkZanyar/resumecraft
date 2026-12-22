import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/permissions/permission_flow.dart';
import '../../../../core/permissions/permission_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../data/location/geocoding_service.dart';
import '../../domain/geo.dart';
import '../viewmodels/nearby_jobs_view_model.dart';
import '../viewmodels/place_search_view_model.dart';
import '../widgets/job_card.dart';
import '../widgets/jobs_map.dart';

/// Nearby jobs on an interactive map, around the user's approximate location
/// or any place they search for.
class NearbyJobsScreen extends ConsumerStatefulWidget {
  const NearbyJobsScreen({super.key});

  @override
  ConsumerState<NearbyJobsScreen> createState() => _NearbyJobsScreenState();
}

class _NearbyJobsScreenState extends ConsumerState<NearbyJobsScreen> {
  double? _dragRadius;
  bool _locating = false;

  Future<void> _useMyLocation() async {
    if (!await ensurePermission(context, ref, AppPermission.location) || !mounted) return;
    setState(() => _locating = true);
    final error = await ref.read(nearbyControllerProvider.notifier).useMyLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          action: error.contains('turned off')
              ? SnackBarAction(
                  label: 'Settings',
                  onPressed: () =>
                      ref.read(placeSearchViewModelProvider.notifier).openLocationSettings(),
                )
              : null,
        ),
      );
    }
  }

  Future<void> _searchPlace() async {
    final place = await showDialog<Place>(
      context: context,
      builder: (_) => const _PlaceSearchDialog(),
    );
    if (place == null || !mounted) return;
    final short = place.name.split(',').take(2).join(',').trim();
    await ref.read(nearbyControllerProvider.notifier).setCenter(place.point, short);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nearbyControllerProvider);
    final ctrl = ref.read(nearbyControllerProvider.notifier);
    final radius = _dragRadius ?? s.radiusKm;
    final isSampleCenter = s.center == sampleCenter && !s.isGps;
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby jobs')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          AppCard(
            child: Row(
              children: [
                Icon(s.isGps ? Icons.my_location_rounded : Icons.place_rounded),
                AppSpacing.gapSm,
                Expanded(child: Text(s.centerLabel, key: const Key('nearby_center'))),
                if (isSampleCenter) const SampleBadge(text: 'Default location'),
              ],
            ),
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('use_my_location'),
                  onPressed: _locating ? null : _useMyLocation,
                  icon: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                  label: const Text('Use my location'),
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _searchPlace,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Search a place'),
                ),
              ),
            ],
          ),
          AppSpacing.gapLg,
          Text(
            'Search radius: ${radius.round()} km',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Slider(
            key: const Key('radius_slider'),
            value: radius,
            min: 5,
            max: NearbyState.maxRadiusKm,
            divisions: 99,
            label: '${radius.round()} km',
            onChanged: (v) => setState(() => _dragRadius = v),
            onChangeEnd: (v) {
              setState(() => _dragRadius = null);
              ctrl.setRadius(v.roundToDouble());
            },
          ),
          SizedBox(
            height: 300,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: JobsMap(center: s.center, radiusKm: s.radiusKm, jobs: s.jobs),
            ),
          ),
          AppSpacing.gapSm,
          Text(
            'Hollow markers are approximate (city-level) positions.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (s.notice != null) ...[
            AppSpacing.gapSm,
            Text(
              s.notice!,
              key: const Key('nearby_notice'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          SectionHeader(
            s.loading ? 'Searching…' : '${s.jobs.length} jobs within ${s.radiusKm.round()} km',
          ),
          if (s.loading && s.jobs.isEmpty)
            const LoadingView()
          else if (s.error != null)
            ErrorView(error: s.error!, onRetry: ctrl.load)
          else ...[
            if (s.shouldOfferWider)
              AppCard(
                key: const Key('widen_offer'),
                color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.jobs.isEmpty
                            ? 'No jobs found within ${s.radiusKm.round()} km.'
                            : 'Only ${s.jobs.length} jobs found within ${s.radiusKm.round()} km.',
                      ),
                    ),
                    TextButton(
                      key: const Key('widen_button'),
                      onPressed: () => ctrl.setRadius(s.widerRadius),
                      child: Text('Widen to ${s.widerRadius.round()} km'),
                    ),
                  ],
                ),
              ),
            AppSpacing.gapSm,
            for (final n in s.jobs)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: JobCard(job: n.job, distanceKm: n.distanceKm),
              ),
            if (s.cachedAt != null)
              Text(
                'Saved ${Formatters.relative(s.cachedAt!)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ],
      ),
    );
  }
}

class _PlaceSearchDialog extends ConsumerStatefulWidget {
  const _PlaceSearchDialog();

  @override
  ConsumerState<_PlaceSearchDialog> createState() => _PlaceSearchDialogState();
}

class _PlaceSearchDialogState extends ConsumerState<_PlaceSearchDialog> {
  final _q = TextEditingController();
  AsyncValue<List<Place>>? _results;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_q.text.trim().isEmpty) return;
    setState(() => _results = const AsyncLoading());
    final r = await ref.read(placeSearchViewModelProvider.notifier).search(_q.text);
    if (!mounted) return;
    setState(
      () => _results = r.when(ok: AsyncData.new, err: (f) => AsyncError(f, StackTrace.current)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Search a place'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _q,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'City or country, e.g. Berlin',
                suffixIcon: IconButton(icon: const Icon(Icons.search_rounded), onPressed: _search),
              ),
            ),
            if (_results != null)
              _results!.when(
                loading: () =>
                    const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                error: (e, _) =>
                    Padding(padding: const EdgeInsets.all(8), child: Text(ErrorView.messageFor(e))),
                data: (list) => list.isEmpty
                    ? const Padding(padding: EdgeInsets.all(8), child: Text('No places found.'))
                    : Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final p in list)
                              ListTile(
                                title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                                onTap: () => Navigator.pop(context, p),
                              ),
                          ],
                        ),
                      ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Search by OpenStreetMap Nominatim', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}
