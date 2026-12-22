import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/geo.dart';
import '../viewmodels/place_search_view_model.dart';

/// Opens a full-screen map where the employer drops the job's pin: tap the
/// map, search for a place, or use the current GPS position. Returns the
/// chosen point, or null when cancelled.
Future<GeoPoint?> pickJobLocation(BuildContext context, {GeoPoint? initial}) =>
    Navigator.of(context).push<GeoPoint>(
      MaterialPageRoute(builder: (_) => JobLocationScreen(initial: initial, editable: true)),
    );

/// Shows a job's pin on a map (read only).
Future<void> showJobLocation(BuildContext context, GeoPoint point, String title) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => JobLocationScreen(initial: point, title: title),
      ),
    );

/// Map with one job pin. With [editable], tapping the map moves the pin and
/// "Use this location" returns it.
class JobLocationScreen extends ConsumerStatefulWidget {
  const JobLocationScreen({super.key, this.initial, this.editable = false, this.title});

  final GeoPoint? initial;
  final bool editable;
  final String? title;

  @override
  ConsumerState<JobLocationScreen> createState() => _JobLocationScreenState();
}

class _JobLocationScreenState extends ConsumerState<JobLocationScreen> {
  final _map = MapController();
  final _query = TextEditingController();
  late GeoPoint? _pin = widget.initial;
  bool _busy = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _moveTo(GeoPoint p, {double zoom = 14}) {
    setState(() => _pin = p);
    _map.move(LatLng(p.latitude, p.longitude), zoom);
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() => _busy = true);
    final r = await ref.read(placeSearchViewModelProvider.notifier).search(q);
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(
      ok: (places) => places.isEmpty
          ? showAppSnackBar(context, 'No place found for "$q".')
          : _moveTo(places.first.point, zoom: 12),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  Future<void> _useMyLocation() async {
    setState(() => _busy = true);
    final r = await ref.read(placeSearchViewModelProvider.notifier).currentPosition();
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(ok: _moveTo, err: (f) => showAppSnackBar(context, f.message, error: true));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final start = _pin ?? sampleCenter;
    final pin = _pin;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editable ? 'Job location' : (widget.title ?? 'Job location')),
        actions: [
          if (widget.editable)
            IconButton(
              tooltip: 'Use my location',
              onPressed: _busy ? null : _useMyLocation,
              icon: const Icon(Icons.my_location_rounded),
            ),
          if (!widget.editable && pin != null)
            IconButton(
              tooltip: 'Open in maps',
              onPressed: () => launchUrl(
                Uri.parse(
                  'geo:${pin.latitude},${pin.longitude}?q=${pin.latitude},${pin.longitude}',
                ),
              ),
              icon: const Icon(Icons.open_in_new_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          if (widget.editable)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: TextField(
                key: const Key('location_search'),
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: 'Search a place',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _busy
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: LatLng(start.latitude, start.longitude),
                initialZoom: _pin == null ? 11 : 14,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onTap: widget.editable
                    ? (_, p) => setState(() => _pin = GeoPoint(p.latitude, p.longitude))
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.resumecraft.resumecraft',
                ),
                if (pin != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(pin.latitude, pin.longitude),
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: Icon(Icons.location_on_rounded, size: 44, color: scheme.tertiary),
                      ),
                    ],
                  ),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      'OpenStreetMap contributors',
                      onTap: () => launchUrl(Uri.parse('https://openstreetmap.org/copyright')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (widget.editable)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        pin == null
                            ? 'Tap the map to drop the pin.'
                            : 'Pin: ${pin.latitude.toStringAsFixed(4)}, '
                                  '${pin.longitude.toStringAsFixed(4)}',
                      ),
                    ),
                    FilledButton(
                      key: const Key('location_confirm'),
                      onPressed: pin == null ? null : () => Navigator.pop(context, pin),
                      child: const Text('Use this location'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
