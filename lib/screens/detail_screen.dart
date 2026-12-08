import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../formatting.dart';
import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/aircraft_image.dart';
import '../widgets/category_chip.dart';

/// Everything known about one aircraft, plus the follow (star) button.
///
/// Receives the [Aircraft] object directly. That is fine while data is
/// static; with auto-refresh (later phases) it would be better to pass the
/// hex and look the aircraft up from the controller so values stay current.
class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.aircraft});

  final Aircraft aircraft;

  @override
  Widget build(BuildContext context) {
    // `select` rebuilds only when this one bool changes, not on every
    // notifyListeners (e.g. someone typing in the list's search field).
    final followed = context.select<AircraftController, bool>(
      (c) => c.isFollowed(aircraft.hex),
    );
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(aircraft.displayName),
        actions: [
          IconButton(
            tooltip: followed ? 'Stop following' : 'Follow',
            icon: Icon(
              followed ? Icons.star : Icons.star_border,
              color: followed ? Colors.amber : null,
            ),
            onPressed: () =>
                context.read<AircraftController>().toggleFollow(aircraft.hex),
          ),
        ],
      ),
      body: ListView(
        children: [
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
                    ('Last seen', formatSeen(aircraft.seenSeconds)),
                  ],
                ),
              ],
            ),
          ),
        ],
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
