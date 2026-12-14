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
  fighter('Fighter'),
  transport('Transport'),
  tanker('Tanker'),
  // Includes airborne early warning (E-3 AWACS): it is surveillance rather
  // than signals intelligence, but a separate category for one aircraft type
  // would be overkill in this app.
  reconnaissance('Reconnaissance'),
  maritimePatrol('Maritime patrol'),
  trainer('Trainer'),
  helicopter('Helicopter'),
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
///
/// Fighters: only EUFI has been seen in the live data so far (RAF Typhoons,
/// 2026-12-14); fighters rarely broadcast ADS-B. The others are from memory
/// of ICAO Doc 8643 and could not be checked against real data.
const Map<String, AircraftTypeInfo> _types = {
  // Fighters
  'EUFI': AircraftTypeInfo(
    'Eurofighter Typhoon',
    AircraftCategory.fighter,
  ), // seen live: ZK381, ZK438
  'F35': AircraftTypeInfo(
    'Lockheed Martin F-35 Lightning II',
    AircraftCategory.fighter,
  ),
  'F16': AircraftTypeInfo(
    'General Dynamics F-16 Fighting Falcon',
    AircraftCategory.fighter,
  ),
  'F15': AircraftTypeInfo(
    'McDonnell Douglas F-15 Eagle',
    AircraftCategory.fighter,
  ),
  'F18H': AircraftTypeInfo('Boeing F/A-18 Hornet', AircraftCategory.fighter),
  'F18S': AircraftTypeInfo(
    'Boeing F/A-18E/F Super Hornet',
    AircraftCategory.fighter,
  ),
  'RFAL': AircraftTypeInfo('Dassault Rafale', AircraftCategory.fighter),
  // "GR4" (from the task) is the RAF variant name, not a designator.
  'TOR': AircraftTypeInfo(
    'Panavia Tornado',
    AircraftCategory.fighter,
  ), // VERIFY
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
  // The C-12 Huron utility transport in military use.
  'BE20': AircraftTypeInfo(
    'Beechcraft King Air 200 (C-12 Huron)',
    AircraftCategory.transport,
  ),
  // Transport, not tanker: in the live data (2026-12-14) most A332s were
  // A330 MRTT tankers (NATO MMF, French Phénix, RAF Voyager), but Spain's
  // T.24 and Canada's early CC-330 Husky airframes appear to be transport
  // A330-200s, and the type code alone can't tell them apart.
  'A332': AircraftTypeInfo(
    'Airbus A330-200 / A330 MRTT',
    AircraftCategory.transport,
  ),

  // Tankers
  'K35R': AircraftTypeInfo(
    'Boeing KC-135R Stratotanker',
    AircraftCategory.tanker,
  ),
  'KC46': AircraftTypeInfo(
    'Boeing KC-46 Pegasus',
    AircraftCategory.tanker,
  ), // VERIFY
  'B762': AircraftTypeInfo(
    'Boeing 767-200 (KC-767 / KC-46 tanker)',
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
  // Trainers (the most common types in the live data, mostly US training
  // flights: TEX2 alone was about 20% of all aircraft)
  'TEX2': AircraftTypeInfo('Beechcraft T-6 Texan II', AircraftCategory.trainer),
  'T38': AircraftTypeInfo('Northrop T-38 Talon', AircraftCategory.trainer),
  'HAWK': AircraftTypeInfo('BAE Systems Hawk', AircraftCategory.trainer),
  'PC21': AircraftTypeInfo('Pilatus PC-21', AircraftCategory.trainer),
  'G115': AircraftTypeInfo(
    'Grob G 115 (Tutor)',
    AircraftCategory.trainer,
  ), // VERIFY
  'G120': AircraftTypeInfo('Grob G 120', AircraftCategory.trainer), // VERIFY
  // Helicopters
  'H60': AircraftTypeInfo(
    'Sikorsky H-60 Black Hawk / Seahawk',
    AircraftCategory.helicopter,
  ),
  'EC45': AircraftTypeInfo(
    'Airbus H145 (UH-72 Lakota)',
    AircraftCategory.helicopter,
  ),
  'H47': AircraftTypeInfo('Boeing CH-47 Chinook', AircraftCategory.helicopter),
  'EC35': AircraftTypeInfo('Airbus H135', AircraftCategory.helicopter),
  'A139': AircraftTypeInfo('Leonardo AW139', AircraftCategory.helicopter),
  'A169': AircraftTypeInfo('Leonardo AW169', AircraftCategory.helicopter),
  'A109': AircraftTypeInfo('Leonardo A109', AircraftCategory.helicopter),
  'EH10': AircraftTypeInfo(
    'Leonardo AW101 Merlin',
    AircraftCategory.helicopter,
  ),
  'H64': AircraftTypeInfo('Boeing AH-64 Apache', AircraftCategory.helicopter),
  'AS65': AircraftTypeInfo(
    'Airbus AS365 Dauphin / Panther',
    AircraftCategory.helicopter,
  ),
  'AS50': AircraftTypeInfo(
    'Airbus AS350 Écureuil',
    AircraftCategory.helicopter,
  ),
  'AS55': AircraftTypeInfo(
    'Airbus AS355 Écureuil 2',
    AircraftCategory.helicopter,
  ), // VERIFY
  'B412': AircraftTypeInfo('Bell 412', AircraftCategory.helicopter),
  'B212': AircraftTypeInfo('Bell 212', AircraftCategory.helicopter), // VERIFY
  'GAZL': AircraftTypeInfo(
    'Aérospatiale Gazelle',
    AircraftCategory.helicopter,
  ), // VERIFY
  'LYNX': AircraftTypeInfo(
    'Westland Lynx',
    AircraftCategory.helicopter,
  ), // VERIFY
};

/// Returns the info for [typeCode], or `null` if the code is missing or not
/// in the table. Callers decide what "unknown" looks like in the UI.
AircraftTypeInfo? lookupAircraftType(String? typeCode) {
  if (typeCode == null) return null;
  return _types[typeCode.trim().toUpperCase()];
}
