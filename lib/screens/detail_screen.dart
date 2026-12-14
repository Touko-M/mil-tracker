import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../formatting.dart';
import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/aircraft_image.dart';
import '../widgets/category_chip.dart';

/// Everything known about one aircraft, plus the follow (star) button.
///
/// Takes only the [hex] and looks the aircraft up in the controller on every
/// build, so the values update with each refresh while the screen is open.
///
/// Stateful because it remembers the last version of the aircraft it saw:
/// if the aircraft disappears from the data (stopped broadcasting, or flew
/// out of receiver coverage) the screen keeps showing those last known
/// values with a "No longer visible" notice instead of crashing or closing.
class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.hex, this.clock = DateTime.now});

  final String hex;

  /// Returns the current time; tests pass a fake one. (`DateTime.now`
  /// without parentheses is the function itself, not a call.)
  final DateTime Function() clock;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Aircraft? _lastKnown;

  /// When the data containing [_lastKnown] arrived.
  DateTime? _lastKnownAt;

  /// Rebuilds the screen every second so that "Last seen", "Updated" and
  /// the "No longer visible" banner count up between refreshes. Without it
  /// those values froze until something else (like the star) rebuilt the
  /// screen. Rebuilding this one small screen once a second is cheap.
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `select` rebuilds only when the selected value changes. A record of
    // two values compares field by field, so this rebuilds after every
    // refresh (new Aircraft object, new time) but not when, say, someone
    // types in the list's search field.
    final (current, updatedAt) = context
        .select<AircraftController, (Aircraft?, DateTime?)>(
          (c) => (c.findByHex(widget.hex), c.lastUpdated),
        );
    final followed = context.select<AircraftController, bool>(
      (c) => c.isFollowed(widget.hex),
    );

    // Remember the latest version we have seen. Assigning fields here
    // without setState is fine: we are already building, and nothing else
    // needs to be told.
    if (current != null) {
      _lastKnown = current;
      _lastKnownAt = updatedAt;
    }
    final aircraft = _lastKnown;
    final lastKnownAt = _lastKnownAt;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(aircraft?.displayName ?? widget.hex.toUpperCase()),
            // When the latest data arrived, so it's visible whether a
            // refresh has landed (or failed) while this screen is open.
            if (updatedAt != null)
              Text(
                'Updated ${formatAgo(widget.clock().difference(updatedAt))}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: followed ? 'Stop following' : 'Follow',
            icon: Icon(
              followed ? Icons.star : Icons.star_border,
              color: followed ? Colors.amber : null,
            ),
            onPressed: () =>
                context.read<AircraftController>().toggleFollow(widget.hex),
          ),
        ],
      ),
      body: aircraft == null || lastKnownAt == null
          // Only reachable if the screen is opened for a hex that was never
          // in the data; navigation in this app always passes a visible one.
          ? const Center(child: Text('This aircraft is not in the data.'))
          : _buildDetails(
              context,
              aircraft,
              // How old the shown values are, in addition to `seen`.
              dataAge: widget.clock().difference(lastKnownAt),
              visible: current != null,
            ),
    );
  }

  Widget _buildDetails(
    BuildContext context,
    Aircraft aircraft, {
    required Duration dataAge,
    required bool visible,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final lastPosition = aircraft.lastPosition;
    // `seen` counts from when the data was fetched; add the data's own age
    // so the value stays right after the aircraft has disappeared.
    final lastSeenAgo = dataAge + _seconds(aircraft.seenSeconds);

    return ListView(
      children: [
        if (!visible) _NoLongerVisibleBanner(lastSeenAgo: lastSeenAgo),
        AircraftImage(aircraft: aircraft),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(aircraft.displayName, style: textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(aircraft.typeName, style: textTheme.titleMedium),
              const SizedBox(height: 12),
              CategoryBadge(category: aircraft.category),
              const SizedBox(height: 24),
              _DataGrid(
                items: [
                  ('Altitude', formatAltitude(aircraft)),
                  ('Speed', formatSpeed(aircraft.groundSpeedKt)),
                  ('Track', formatTrack(aircraft.trackDeg)),
                  ('Squawk', orMissing(aircraft.squawk)),
                  ('Registration', orMissing(aircraft.registration)),
                  ('Hex', aircraft.hex.toUpperCase()),
                  ('Last seen', formatAgo(lastSeenAgo)),
                  ('Position source', aircraft.positionSource.label),
                  if (lastPosition != null)
                    (
                      'Last known position',
                      '${formatLatLon(lastPosition.latitude, lastPosition.longitude)}'
                          ', ${formatAgo(dataAge + _seconds(lastPosition.seenSeconds))}',
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Duration _seconds(double? seconds) =>
    Duration(milliseconds: ((seconds ?? 0) * 1000).round());

/// Shown at the top when the aircraft is missing from the latest data.
class _NoLongerVisibleBanner extends StatelessWidget {
  const _NoLongerVisibleBanner({required this.lastSeenAgo});

  final Duration lastSeenAgo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          spacing: 12,
          children: [
            Icon(Icons.visibility_off, color: colors.onErrorContainer),
            Expanded(
              child: Text(
                'No longer visible – last seen ${formatAgo(lastSeenAgo)}.\n'
                'It may have stopped broadcasting or left receiver coverage. '
                'Showing the last known values.',
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-column grid of label/value pairs.
///
/// `(String, String)` is a Dart 3 *record* – an anonymous tuple, like
/// `(String, String)` in Rust. Good for small throwaway groupings where a
/// named class would be noise.
class _DataGrid extends StatelessWidget {
  const _DataGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const spacing = 12.0;

    // LayoutBuilder tells us the available width so each cell can take half.
    // Unlike GridView with a fixed aspect ratio, Wrap lets cells grow
    // vertically with large system font sizes instead of overflowing.
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final (label, value) in items)
              SizedBox(
                width: cellWidth,
                child: Card.outlined(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: textTheme.labelMedium),
                        const SizedBox(height: 4),
                        Text(value, style: textTheme.titleMedium),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
