/// Lookup table: ICAO aircraft type designator -> full name and category.
///
/// The ADS-B data only gives the short ICAO code in the `t` field
/// (e.g. "K35R"), so the UI uses this table to show something readable.
library;

/// Broad role of an aircraft. Used for marker colours and list filters.
///
/// This is an "enhanced enum": each value carries a human-readable [label],
/// similar to a Kotlin enum class with a constructor parameter.
enum AircraftCategory {
  transport('Transport'),
  tanker('Tanker'),
  // Includes airborne early warning (E-3 AWACS): it is surveillance rather
  // than signals intelligence, but a separate category for one aircraft type
  // would be overkill in this app.
  reconnaissance('Reconnaissance'),
  maritimePatrol('Maritime patrol'),
  other('Other');

  const AircraftCategory(this.label);

  final String label;
}

class AircraftTypeInfo {
  const AircraftTypeInfo(this.name, this.category);

  final String name;
  final AircraftCategory category;
}

/// Keys are ICAO type designators exactly as they appear in the `t` field.
const Map<String, AircraftTypeInfo> _types = {
  // Transport
  'C17': AircraftTypeInfo(
    'Boeing C-17 Globemaster III',
    AircraftCategory.transport,
  ),
  'A400': AircraftTypeInfo('Airbus A400M Atlas', AircraftCategory.transport),
  'C130': AircraftTypeInfo(
    'Lockheed C-130 Hercules',
    AircraftCategory.transport,
  ),
  'C30J': AircraftTypeInfo(
    'Lockheed Martin C-130J Super Hercules',
    AircraftCategory.transport,
  ),
  'C5M': AircraftTypeInfo(
    'Lockheed C-5M Super Galaxy',
    AircraftCategory.transport,
  ), // VERIFY
  'C27J': AircraftTypeInfo(
    'Leonardo C-27J Spartan',
    AircraftCategory.transport,
  ),
  'C295': AircraftTypeInfo('Airbus C295', AircraftCategory.transport),

  // Tankers
  'K35R': AircraftTypeInfo(
    'Boeing KC-135R Stratotanker',
    AircraftCategory.tanker,
  ),
  'KC46': AircraftTypeInfo(
    'Boeing KC-46 Pegasus',
    AircraftCategory.tanker,
  ), // VERIFY
  // Reconnaissance / surveillance
  'R135': AircraftTypeInfo('Boeing RC-135', AircraftCategory.reconnaissance),
  'E3TF': AircraftTypeInfo(
    'Boeing E-3 Sentry (AWACS)',
    AircraftCategory.reconnaissance,
  ),
  'E3CF': AircraftTypeInfo(
    'Boeing E-3 Sentry (AWACS, CFM56)',
    AircraftCategory.reconnaissance,
  ), // VERIFY
  'Q4': AircraftTypeInfo(
    'Northrop Grumman RQ-4 Global Hawk',
    AircraftCategory.reconnaissance,
  ), // VERIFY
  // Maritime patrol
  'P8': AircraftTypeInfo(
    'Boeing P-8 Poseidon',
    AircraftCategory.maritimePatrol,
  ),
  'P3': AircraftTypeInfo(
    'Lockheed P-3 Orion',
    AircraftCategory.maritimePatrol,
  ), // VERIFY
};

/// Returns the info for [typeCode], or `null` if the code is missing or not
/// in the table. Callers decide what "unknown" looks like in the UI.
AircraftTypeInfo? lookupAircraftType(String? typeCode) {
  if (typeCode == null) return null;
  return _types[typeCode.trim().toUpperCase()];
}
