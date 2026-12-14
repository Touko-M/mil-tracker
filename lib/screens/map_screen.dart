import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/aircraft_marker.dart';
import '../widgets/error_retry_view.dart';
import '../widgets/open_url.dart';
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
      MaterialPageRoute<void>(builder: (_) => DetailScreen(hex: aircraft.hex)),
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
    // Followed aircraft last, so their markers are drawn on top.
    final markerOrder = [
      ...onMap.where((a) => !controller.isFollowed(a.hex)),
      ...onMap.where((a) => controller.isFollowed(a.hex)),
    ];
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
        Loaded() => Stack(
          children: [
            _buildMap(context, controller, markerOrder),
            // An empty map looks broken; say why it's empty instead.
            if (onMap.isEmpty)
              _MapEmptyOverlay(
                filtersActive: controller.hasActiveFilters,
                onClearFilters: controller.clearFilters,
              ),
          ],
        ),
      },
    );
  }

  Widget _buildMap(
    BuildContext context,
    AircraftController controller,
    List<Aircraft> markerOrder,
  ) => FlutterMap(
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
          for (final aircraft in markerOrder)
            Marker(
              // `!` is safe: onMap only contains aircraft with
              // hasPosition. Dart can't prove that itself because it
              // doesn't promote fields/getters to non-null.
              point: LatLng(aircraft.latitude!, aircraft.longitude!),
              // Followed: a bit larger, to make room for the ring.
              width: controller.isFollowed(aircraft.hex) ? 48 : 40,
              height: controller.isFollowed(aircraft.hex) ? 48 : 40,
              child: AircraftMarker(
                aircraft: aircraft,
                followed: controller.isFollowed(aircraft.hex),
                onTap: () => _openDetails(context, aircraft),
              ),
            ),
        ],
      ),
      // Both data sources are under the ODbL, which requires
      // attribution: OpenStreetMap for the tiles, adsb.lol for the
      // aircraft. flutter_map 8.4 deprecates RichAttributionWidget in
      // favour of ExpandableAttributionLayer; kept permanently
      // expanded so the attribution is always visible. Each line
      // opens its source's page.
      SafeArea(
        child: ExpandableAttributionLayer(
          initialExpansionDuration: null,
          forceInitialExpansionDurationElapse: false,
          minimizeOnMapEvent: (_) => false,
          expandedBuilder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: () =>
                    openUrl(context, 'https://www.openstreetmap.org/copyright'),
                child: const Text('Map © OpenStreetMap contributors'),
              ),
              GestureDetector(
                onTap: () => openUrl(
                  context,
                  'https://www.adsb.lol/docs/open-data/api/',
                ),
                child: const Text('Aircraft data: adsb.lol (ODbL)'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Card in the middle of the map when there are no markers to show.
class _MapEmptyOverlay extends StatelessWidget {
  const _MapEmptyOverlay({
    required this.filtersActive,
    required this.onClearFilters,
  });

  final bool filtersActive;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        margin: const EdgeInsets.all(32),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(filtersActive ? Icons.search_off : Icons.flight, size: 40),
              const SizedBox(height: 12),
              Text(
                filtersActive
                    ? 'No aircraft on the map match your filters.'
                    : 'No military aircraft are sending a position '
                          'right now.',
                textAlign: TextAlign.center,
              ),
              if (filtersActive) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onClearFilters,
                  icon: const Icon(Icons.filter_alt_off),
                  label: const Text('Clear filters'),
                ),
              ],
            ],
          ),
        ),
      ),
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
