/// Display formatting for aircraft values. Every function accepts null and
/// returns [missingValue] for it, so the UI never has to null-check.
library;

import 'models/aircraft.dart';

/// Shown for any value the aircraft didn't broadcast (an en dash).
const String missingValue = '–';

String formatAltitude(Aircraft a) {
  if (a.onGround) return 'Ground';
  final alt = a.altitudeFt;
  if (alt == null) return missingValue;
  return '${_thousands(alt)} ft';
}

String formatSpeed(double? knots) =>
    knots == null ? missingValue : '${knots.round()} kt';

/// Track as a three-digit compass heading, e.g. "095°".
String formatTrack(double? degrees) {
  if (degrees == null) return missingValue;
  final rounded = degrees.round() % 360;
  return '${rounded.toString().padLeft(3, '0')}°';
}

String formatSeen(double? seconds) {
  if (seconds == null) return missingValue;
  if (seconds < 60) return '${seconds.round()} s ago';
  return '${(seconds / 60).round()} min ago';
}

/// A [Duration] as "12 s ago" / "3 min ago". Negative durations (device
/// clock changed) are shown as 0 s rather than "-5 s ago".
String formatAgo(Duration age) =>
    formatSeen(age.isNegative ? 0 : age.inSeconds.toDouble());

/// "54.910, 13.370" (3 decimals is about 100 m – plenty for a phone screen).
String formatLatLon(double latitude, double longitude) =>
    '${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)}';

String orMissing(String? value) => value ?? missingValue;

/// 24000 -> "24,000". Written by hand to avoid adding the intl package
/// for one function.
String _thousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
