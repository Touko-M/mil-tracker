import 'package:material_ui/material_ui.dart';

import '../data/aircraft_types.dart';

/// Colours and icons for categories.
///
/// An *extension* adds members to an existing type without changing it
/// (like a Kotlin extension property). This keeps `aircraft_types.dart` free
/// of UI code while still allowing `category.color` in widgets.
extension CategoryStyle on AircraftCategory {
  Color get color => switch (this) {
    AircraftCategory.fighter => Colors.red.shade700,
    AircraftCategory.transport => Colors.blue.shade700,
    AircraftCategory.tanker => Colors.orange.shade800,
    AircraftCategory.reconnaissance => Colors.purple.shade600,
    AircraftCategory.maritimePatrol => Colors.teal.shade600,
    AircraftCategory.trainer => Colors.green.shade700,
    AircraftCategory.helicopter => Colors.brown.shade500,
    AircraftCategory.other => Colors.blueGrey.shade500,
  };

  IconData get icon => switch (this) {
    // Material has no fighter-jet icon; a rocket reads as "fast".
    AircraftCategory.fighter => Icons.rocket_launch,
    AircraftCategory.transport => Icons.inventory_2,
    AircraftCategory.tanker => Icons.local_gas_station,
    AircraftCategory.reconnaissance => Icons.radar,
    AircraftCategory.maritimePatrol => Icons.anchor,
    AircraftCategory.trainer => Icons.school,
    // No helicopter icon in Material Icons; this one resembles a turning
    // rotor seen from above. (Icons.toys, used before, is a toy car.)
    AircraftCategory.helicopter => Icons.cyclone,
    AircraftCategory.other => Icons.flight,
  };
}
