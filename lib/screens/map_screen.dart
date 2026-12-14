import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/aircraft_marker.dart';
import '../widgets/error_retry_view.dart';
import '../widgets/refresh_feedback.dart';
import '../widgets/updated_ago_text.dart';
import 'detail_screen.dart';
import 'list_screen.dart';

/// Start screen: OpenStreetMap with one marker per aircraft.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  /// Over the Baltic Sea.
  static const _initialCenter = LatLng(58, 20);
  static const _initialZoom = 4.0;

  void _openDetails(BuildContext context, Aircraft aircraft) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => DetailScreen(aircraft: aircraft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AircraftController>();
    // Uses the same filtered list as the list screen, minus aircraft that
    // don't broadcast a position (they can't be drawn).
    final onMap = controller.filteredAircraft
        .where((a) => a.hasPosition)
        .toList();
    final total = controller.allAircraft.where((a) => a.hasPosition).length;
    final updatedAt = controller.lastUpdated;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Military aircraft'),
            if (updatedAt != null)
              UpdatedAgoText(
                updatedAt: updatedAt,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          if (controller.state is Loaded)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(
                avatar: const Icon(Icons.flight, size: 18),
                // "3 / 9" when filters hide some aircraft, otherwise "9".
                label: Text(
                  controller.hasActiveFilters
                      ? '${onMap.length} / $total'
                      : '$total',
                ),
              ),
            ),
          if (controller.state is Loaded) _RefreshButton(controller),
          IconButton(
            tooltip: 'Aircraft list',
            icon: const Icon(Icons.list),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ListScreen()),
            ),
          ),
        ],
      ),
      body: switch (controller.state) {
        Loading() => const Center(child: CircularProgressIndicator()),
        LoadFailed(:final message) => ErrorRetryView(
          message: message,
          onRetry: controller.load,
        ),
        Loaded() => FlutterMap(
          options: const MapOptions(
            initialCenter: _initialCenter,
            initialZoom: _initialZoom,
            // Rotation disabled: with a rotated map, "track 90°" would no
            // longer point to the right on screen, which is confusing.
            interactionOptions: InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              // OSM's tile usage policy requires an identifying User-Agent;
              // flutter_map builds it from this. Must match the app's
              // applicationId (android/app/build.gradle.kts).
              userAgentPackageName: 'fi.tamk.mil_tracker',
            ),
            MarkerLayer(
              markers: [
                for (final aircraft in onMap)
                  Marker(
                    // `!` is safe: onMap only contains aircraft with
                    // hasPosition. Dart can't prove that itself because it
                    // doesn't promote fields/getters to non-null.
                    point: LatLng(aircraft.latitude!, aircraft.longitude!),
                    width: 40,
                    height: 40,
                    child: AircraftMarker(
                      aircraft: aircraft,
                      onTap: () => _openDetails(context, aircraft),
                    ),
                  ),
              ],
            ),
            // Required by the OSM licence (ODbL). The task asked for
            // RichAttributionWidget, but flutter_map 8.4 deprecates it (it
            // depends on Material, which is being split out of Flutter) in
            // favour of ExpandableAttributionLayer. Kept permanently
            // expanded so the attribution is always visible.
            SafeArea(
              child: ExpandableAttributionLayer(
                initialExpansionDuration: null,
                forceInitialExpansionDurationElapse: false,
                minimizeOnMapEvent: (_) => false,
                expandedBuilder: (_) =>
                    const Text('© OpenStreetMap contributors'),
              ),
            ),
          ],
        ),
      },
    );
  }
}

/// Refresh button that turns into a small spinner while a refresh runs.
/// The map and its markers stay visible the whole time.
class _RefreshButton extends StatelessWidget {
  const _RefreshButton(this.controller);

  final AircraftController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.isRefreshing) {
      // Same 48x48 footprint as an IconButton, so the app bar doesn't jump.
      return const SizedBox.square(
        dimension: 48,
        child: Padding(
          padding: EdgeInsets.all(14),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      tooltip: 'Refresh',
      icon: const Icon(Icons.refresh),
      onPressed: () => refreshWithFeedback(context, manual: true),
    );
  }
}
