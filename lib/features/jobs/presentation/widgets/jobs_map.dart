import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/routes.dart';
import '../../domain/geo.dart';
import '../viewmodels/nearby_jobs_view_model.dart';

/// Interactive OpenStreetMap with clustered job markers and the search radius.
/// Approximate (city-level) positions use a hollow marker.
class JobsMap extends StatefulWidget {
  const JobsMap({super.key, required this.center, required this.radiusKm, required this.jobs});

  final GeoPoint center;
  final double radiusKm;
  final List<NearbyJob> jobs;

  @override
  State<JobsMap> createState() => _JobsMapState();
}

class _JobsMapState extends State<JobsMap> {
  final _map = MapController();
  bool _ready = false;

  LatLng get _center => LatLng(widget.center.latitude, widget.center.longitude);

  double _zoomFor(double km) => switch (km) {
    <= 10 => 11.5,
    <= 25 => 10,
    <= 50 => 9,
    <= 100 => 8,
    <= 200 => 7,
    _ => 6,
  };

  @override
  void didUpdateWidget(JobsMap old) {
    super.didUpdateWidget(old);
    if (_ready && (old.center != widget.center || old.radiusKm != widget.radiusKm)) {
      _map.move(_center, _zoomFor(widget.radiusKm));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: _center,
        initialZoom: _zoomFor(widget.radiusKm),
        onMapReady: () => _ready = true,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.resumecraft.resumecraft',
        ),
        CircleLayer(
          circles: [
            CircleMarker(
              point: _center,
              radius: widget.radiusKm * 1000,
              useRadiusInMeter: true,
              color: scheme.secondary.withValues(alpha: 0.08),
              borderColor: scheme.secondary,
              borderStrokeWidth: 1.5,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: _center,
              width: 28,
              height: 28,
              child: Icon(Icons.my_location_rounded, color: scheme.secondary),
            ),
          ],
        ),
        MarkerClusterLayerWidget(
          options: MarkerClusterLayerOptions(
            maxClusterRadius: 45,
            size: const Size(40, 40),
            markers: [
              for (final n in widget.jobs)
                Marker(
                  point: LatLng(n.job.latitude!, n.job.longitude!),
                  width: 36,
                  height: 36,
                  alignment: Alignment.topCenter,
                  child: GestureDetector(
                    onTap: () => context.push(Routes.jobDetails(n.job.jobId)),
                    child: Tooltip(
                      message:
                          '${n.job.title} · ${n.job.company}'
                          '${n.job.locationIsApproximate ? ' (approximate position)' : ''}',
                      child: Icon(
                        n.job.locationIsApproximate
                            ? Icons.location_on_outlined
                            : Icons.location_on_rounded,
                        size: 36,
                        color: scheme.tertiary,
                      ),
                    ),
                  ),
                ),
            ],
            builder: (context, markers) => Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
              child: Text(
                '${markers.length}',
                style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w700),
              ),
            ),
          ),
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
    );
  }
}
