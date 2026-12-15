import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/aircraft_types.dart';
import '../models/aircraft.dart';
import 'category_icon.dart';
import 'category_style.dart';

/// Aircraft icon for the map: rotated to the aircraft's track and coloured
/// by category.
class AircraftMarker extends StatelessWidget {
  const AircraftMarker({
    super.key,
    required this.aircraft,
    required this.onTap,
    this.followed = false,
  });

  final Aircraft aircraft;
  final VoidCallback onTap;

  /// Followed aircraft get an amber ring so they stand out on a busy map.
  final bool followed;

  @override
  Widget build(BuildContext context) {
    // Both icons point up (north), so rotating by the track angle makes it
    // point where the aircraft is heading. Transform.rotate wants radians.
    // No track -> no rotation rather than a crash.
    final angle = (aircraft.trackDeg ?? 0) * math.pi / 180;

    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: aircraft.displayName,
        child: DecoratedBox(
          // No ring -> an empty decoration that draws nothing.
          decoration: followed
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.7),
                  border: Border.all(color: Colors.amber.shade700, width: 3),
                )
              : const BoxDecoration(),
          child: Center(
            child: Transform.rotate(
              angle: angle,
              child: aircraft.category == AircraftCategory.helicopter
                  ? HelicopterIcon(
                      color: aircraft.category.color,
                      size: 32,
                      halo: true,
                    )
                  : Icon(
                      Icons.flight,
                      size: 32,
                      color: aircraft.category.color,
                      // White halo keeps the icon readable on any map
                      // background.
                      shadows: const [
                        Shadow(color: Colors.white, blurRadius: 4),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
