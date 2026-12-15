import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/location_service.dart';
import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/about_app.dart';
import '../widgets/aircraft_marker.dart';
import '../widgets/empty_filter_message.dart';
import '../widgets/error_retry_view.dart';
import '../widgets/open_url.dart';
import '../widgets/refresh_feedback.dart';
import '../widgets/updated_ago_text.dart';
import 'detail_screen.dart';
import 'list_screen.dart';

/// Start screen: OpenStreetMap with one marker per aircraft.
///
/// Stateful for the "Centre on me" feature: it owns the [MapController]
/// that moves the map, and remembers the user's position. Like the photo
/// lookup, that is local UI state, so it doesn't go into the global
/// AircraftController.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  /// Over the Baltic Sea.
  static const _initialCenter = LatLng(58, 20);
  static const _initialZoom = 4.0;

  /// Zoom level after "Centre on me": roughly a region of a country.
  static const _myLocationZoom = 7.0;

  final _mapController = MapController();
  LatLng? _myPosition;
  bool _locating = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  /// Asks for the location (and only now, on the button press, for the
  /// permission) and centres the map on it. Every failure ends in a
  /// SnackBar; the rest of the map keeps working.
  Future<void> _centreOnMe() async {
    final location = context.read<LocationService>();
    final messenger = ScaffoldMessenger.of(context); // before the await
    setState(() => _locating = true);
    final result = await location.currentLocation();
    if (!mounted) return; // the screen may be gone after the await
    setState(() => _locating = false);

    void show(String text, {SnackBarAction? action}) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: action,
          // Longer than the default 4 s when there's a button to press.
          duration: Duration(seconds: action == null ? 4 : 8),
          // A SnackBar with an action otherwise stays until dismissed,
          // covering the attribution and the button.
          persist: false,
        ),
      );

    switch (result) {
      case LocationFound(:final position):
        setState(() => _myPosition = position);
        // Zoom in, but never out if the user is already closer.
        _mapController.move(
          position,
          math.max(_mapController.camera.zoom, _myLocationZoom),
        );
      case LocationDenied():
        show(
          'Location permission denied. The map works without it; '
          'tap the button again if you change your mind.',
        );
      case LocationDeniedForever():
        show(
          'Location permission is blocked for this app. '
          'You can allow it in the app settings.',
          action: SnackBarAction(
            label: 'Open settings',
            onPressed: location.openAppSettings,
          ),
        );
      case LocationServiceOff():
        show(
          'Location is turned off on this phone.',
          action: SnackBarAction(
            label: 'Settings',
            onPressed: location.openLocationSettings,
          ),
        );
      case LocationUnavailable():
        show("Couldn't find your location. Try again in a moment.");
    }
  }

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
            const Text('Mil Tracker'),
            // Shrinks a little on narrow phones instead of cutting off the
            // end, which is the part that changes.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: updatedAt == null
                  ? Text(
                      'Military aircraft',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  : UpdatedAgoText(
                      prefix: 'Military aircraft · ',
                      updatedAt: updatedAt,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
            ),
          ],
        ),
        actions: [
          if (controller.state is Loaded) _RefreshButton(controller),
          IconButton(
            tooltip: 'Aircraft list',
            icon: const Icon(Icons.list),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ListScreen()),
            ),
          ),
          IconButton(
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAboutApp(context),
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
            Positioned(
              left: 12,
              top: 4,
              child: _CountChip(
                shown: onMap.length,
                total: total,
                filtersActive: controller.hasActiveFilters,
                onClearFilters: controller.clearFilters,
              ),
            ),
            // Above the attribution in the bottom-right corner.
            Positioned(
              right: 16,
              bottom: 72,
              child: FloatingActionButton.small(
                tooltip: 'Centre on me',
                onPressed: _locating ? null : _centreOnMe,
                child: _locating
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ),
            // An empty map looks broken; say why it's empty instead.
            if (onMap.isEmpty)
              _MapEmptyOverlay(
                filtersActive: controller.hasActiveFilters,
                message: controller.hasActiveFilters
                    ? emptyFilterMessage(
                        controller,
                        fallback: 'No aircraft on the map match your filters.',
                      )
                    : 'No military aircraft are sending a position right now.',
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
    mapController: _mapController,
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
      // The user's own position, below the aircraft so they stay tappable.
      if (_myPosition case final myPosition?)
        MarkerLayer(
          markers: [
            Marker(
              point: myPosition,
              width: 22,
              height: 22,
              child: const _MyLocationDot(),
            ),
          ],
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

/// How many aircraft the map shows. With filters on it is highlighted, says
/// e.g. "3 / 9" and gets an "x" that clears them, so a nearly empty map
/// explains itself and the user doesn't have to go to the list to undo it.
class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.shown,
    required this.total,
    required this.filtersActive,
    required this.onClearFilters,
  });

  final int shown;
  final int total;
  final bool filtersActive;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Chip(
      elevation: 2,
      backgroundColor: filtersActive ? colors.primaryContainer : colors.surface,
      avatar: Icon(filtersActive ? Icons.filter_alt : Icons.flight, size: 18),
      label: Text(filtersActive ? '$shown / $total' : '$total'),
      deleteIcon: const Icon(Icons.close, size: 18),
      deleteButtonTooltipMessage: 'Clear filters',
      // Null hides the "x".
      onDeleted: filtersActive ? onClearFilters : null,
    );
  }
}

/// Card in the middle of the map when there are no markers to show.
class _MapEmptyOverlay extends StatelessWidget {
  const _MapEmptyOverlay({
    required this.filtersActive,
    required this.message,
    required this.onClearFilters,
  });

  final bool filtersActive;
  final String message;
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
              Text(message, textAlign: TextAlign.center),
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

/// Blue dot with a white border, the usual "you are here" marker.
class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Your location',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.blue.shade600,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
      ),
    );
  }
}
