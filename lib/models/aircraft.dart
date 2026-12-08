import 'dart:convert';

import '../data/aircraft_types.dart';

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
    );
  }

  /// True if the aircraft can be drawn on the map.
  bool get hasPosition => latitude != null && longitude != null;

  /// What to show as the aircraft's name: callsign, or the hex code if the
  /// aircraft is not broadcasting a callsign.
  String get displayName => callsign ?? hex.toUpperCase();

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
    try {
      result.add(Aircraft.fromJson(entry));
    } on FormatException {
      // Skip a single malformed entry rather than losing all aircraft.
    }
  }
  return result;
}

double? _toDouble(Object? value) => value is num ? value.toDouble() : null;

/// Trims strings and turns blank ones into null. Non-strings become null.
String? _cleanString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
