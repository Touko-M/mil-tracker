import 'dart:convert';

import '../data/aircraft_types.dart';

/// How the aircraft's position was obtained, from the API's `type` and
/// `mlat` fields. [label] is shown on the detail screen.
enum PositionSource {
  adsb('ADS-B'),
  mlat('MLAT (calculated by receivers)'),
  relayed('Relayed (TIS-B / ADS-R)'),
  none('No position (Mode S only)'),
  unknown('Unknown');

  const PositionSource(this.label);

  final String label;
}

/// The API's `lastPosition`: where an aircraft that no longer sends its
/// position was last located.
///
/// A *named record* type: like a tiny immutable class with named fields but
/// no class declaration. `typedef` just gives the record type a name.
typedef LastPosition = ({
  double latitude,
  double longitude,

  /// Seconds before the response that this position was received.
  double? seenSeconds,
});

/// One aircraft from an ADSBExchange v2-compatible response (adsb.lol uses
/// the same format). Only [hex] is guaranteed; everything else may be missing
/// because aircraft broadcast different subsets of data.
///
/// Immutable: all fields are `final`, like a Kotlin `data class` with `val`s.
class Aircraft {
  const Aircraft({
    required this.hex,
    this.callsign,
    this.registration,
    this.typeCode,
    this.latitude,
    this.longitude,
    this.altitudeFt,
    this.onGround = false,
    this.groundSpeedKt,
    this.trackDeg,
    this.squawk,
    this.seenSeconds,
    this.sourceType,
    this.mlatFields = const [],
    this.lastPosition,
  });

  /// 24-bit ICAO transponder address as hex, e.g. "ae1234". Unique per airframe.
  final String hex;

  /// `flight`: trimmed callsign, e.g. "RCH431". Null if missing or blank.
  final String? callsign;

  /// `r`: registration / serial, e.g. "07-7183".
  final String? registration;

  /// `t`: ICAO type designator, e.g. "C17".
  final String? typeCode;

  final double? latitude;
  final double? longitude;

  /// `alt_baro` in feet. Null when unknown *or* when on the ground.
  final int? altitudeFt;

  /// True when `alt_baro` was the string "ground".
  final bool onGround;

  /// `gs`: ground speed in knots.
  final double? groundSpeedKt;

  /// `track`: direction of travel in degrees (0 = north, clockwise).
  final double? trackDeg;

  final String? squawk;

  /// `seen`: seconds since the last message from this aircraft.
  final double? seenSeconds;

  /// `type`: how the data was received, e.g. "adsb_icao", "mlat", "mode_s".
  final String? sourceType;

  /// `mlat`: names of the fields that were calculated by multilateration,
  /// e.g. ["lat", "lon", "gs"]. Usually empty.
  final List<String> mlatFields;

  /// `lastPosition`: only present for aircraft that have stopped sending a
  /// position. Shown on the detail screen, never drawn on the map.
  final LastPosition? lastPosition;

  /// Parses one entry of the `ac` array.
  ///
  /// Uses type checks (`is num`) instead of casts (`as num`) so that an
  /// unexpected value becomes null instead of throwing. Only a missing or
  /// non-string `hex` is treated as an error, because without it we cannot
  /// identify the aircraft.
  factory Aircraft.fromJson(Map<String, dynamic> json) {
    final hex = json['hex'];
    if (hex is! String || hex.trim().isEmpty) {
      throw FormatException('Aircraft entry without hex: $json');
    }

    final altBaro = json['alt_baro'];

    return Aircraft(
      hex: hex.trim().toLowerCase(),
      callsign: _cleanString(json['flight']),
      registration: _cleanString(json['r']),
      typeCode: _cleanString(json['t']),
      latitude: _toDouble(json['lat']),
      longitude: _toDouble(json['lon']),
      altitudeFt: altBaro is num ? altBaro.round() : null,
      onGround: altBaro == 'ground',
      groundSpeedKt: _toDouble(json['gs']),
      trackDeg: _toDouble(json['track']),
      squawk: _cleanString(json['squawk']),
      seenSeconds: _toDouble(json['seen']),
      sourceType: _cleanString(json['type']),
      mlatFields: [
        if (json['mlat'] case final List<dynamic> fields)
          for (final field in fields)
            if (field is String) field,
      ],
      lastPosition: _parseLastPosition(json['lastPosition']),
    );
  }

  /// True if the aircraft can be drawn on the map.
  bool get hasPosition => latitude != null && longitude != null;

  /// What to show as the aircraft's name: callsign, or the hex code if the
  /// aircraft is not broadcasting a callsign.
  String get displayName => callsign ?? hex.toUpperCase();

  /// Where the current position comes from. Rules agreed for this app:
  /// no lat/lon -> none; MLAT if `type` says so or `lat` was calculated by
  /// MLAT; `adsb_*` -> ADS-B; `tisb_*` / `adsr_*` -> relayed.
  PositionSource get positionSource {
    final type = sourceType ?? '';
    if (!hasPosition) return PositionSource.none;
    if (type == 'mlat' || mlatFields.contains('lat')) {
      return PositionSource.mlat;
    }
    if (type.startsWith('adsb_')) return PositionSource.adsb;
    if (type.startsWith('tisb_') || type.startsWith('adsr_')) {
      return PositionSource.relayed;
    }
    return PositionSource.unknown;
  }

  AircraftCategory get category =>
      lookupAircraftType(typeCode)?.category ?? AircraftCategory.other;

  /// Full type name from the table, falling back to the raw code.
  String get typeName =>
      lookupAircraftType(typeCode)?.name ?? typeCode ?? 'Unknown type';
}

/// Parses a whole API response body: `{"ac": [ {...}, {...} ], ...}`.
///
/// Lives next to the model (not in the mock repository) so that the real HTTP
/// repository in phase 2 can reuse it unchanged. Entries without a valid hex
/// are skipped instead of failing the whole list.
List<Aircraft> parseAircraftResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Expected a JSON object at the top level');
  }
  final list = decoded['ac'];
  if (list is! List) return const [];

  final result = <Aircraft>[];
  for (final entry in list) {
    if (entry is! Map<String, dynamic>) continue;
    if (isGroundTransmitter(entry)) continue;
    try {
      result.add(Aircraft.fromJson(entry));
    } on FormatException {
      // Skip a single malformed entry rather than losing all aircraft.
    }
  }
  return result;
}

LastPosition? _parseLastPosition(Object? json) {
  if (json is! Map<String, dynamic>) return null;
  final lat = _toDouble(json['lat']);
  final lon = _toDouble(json['lon']);
  if (lat == null || lon == null) return null;
  return (
    latitude: lat,
    longitude: lon,
    seenSeconds: _toDouble(json['seen_pos']),
  );
}

/// True for entries that are not aircraft: fixed ground and test
/// transmitters that the adsb.lol database marks with type "TWR".
///
/// Seen in the live data (2026-12-14): every TWR entry also had the
/// registration "TWR", callsigns like "TEST1234", "PHXT01" or "GAFTT07",
/// and either no position, a ground speed under 1 kt at -1000 ft, or a test
/// squawk (7777) at an impossible 62,700 ft. Checking the type code alone is
/// enough and easy to explain; the other signs only confirmed it.
bool isGroundTransmitter(Map<String, dynamic> json) =>
    json['t'] is String && (json['t'] as String).trim().toUpperCase() == 'TWR';

double? _toDouble(Object? value) => value is num ? value.toDouble() : null;

/// Trims strings and turns blank ones into null. Non-strings become null.
String? _cleanString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
