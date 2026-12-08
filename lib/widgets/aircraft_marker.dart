import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/aircraft.dart';
import 'category_style.dart';

/// Aircraft icon for the map: rotated to the aircraft's track and coloured
/// by category.
class AircraftMarker extends StatelessWidget {
  const AircraftMarker({
    super.key,
    required this.aircraft,
    required this.onTap,
  });

  final Aircraft aircraft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Icons.flight points up (north), so rotating by the track angle makes it
    // point where the aircraft is heading. Transform.rotate wants radians.
    // No track -> no rotation rather than a crash.
    final angle = (aircraft.trackDeg ?? 0) * math.pi / 180;

    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: aircraft.displayName,
        child: Transform.rotate(
          angle: angle,
          child: Icon(
            Icons.flight,
            size: 32,
            color: aircraft.category.color,
            // White halo keeps the icon readable on any map background.
            shadows: const [Shadow(color: Colors.white, blurRadius: 4)],
          ),
        ),
      ),
    );
  }
}
