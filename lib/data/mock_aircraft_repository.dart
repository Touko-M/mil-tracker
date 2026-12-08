import '../models/aircraft.dart';
import 'aircraft_repository.dart';

/// Phase 1 data source: fixed sample data, no network.
///
/// The data is a JSON string in the same shape as the adsb.lol
/// `/v2/mil` response and goes through the same parser the real repository
/// will use, so the parsing code is exercised already now.
class MockAircraftRepository implements AircraftRepository {
  const MockAircraftRepository({
    this.delay = const Duration(milliseconds: 800),
  });

  /// Artificial latency so the loading spinner is visible.
  final Duration delay;

  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async {
    await Future<void>.delayed(delay);
    return parseAircraftResponse(_sampleResponse);
  }
}

// Sample data. Callsigns, registrations and hex codes look realistic but are
// made up. Deliberate edge cases:
//  - 4b1a07: no "flight" (callsign) -> list shows the hex instead
//  - 3f6b2c: "alt_baro": "ground"
//  - 48d8a1: only hex + position, unknown type -> category "other"
//  - ae6a12: no lat/lon -> appears in the list but not on the map
//  - several aircraft have no squawk / speed
const String _sampleResponse = '''
{
  "now": 1765180800.0,
  "total": 10,
  "ac": [
    {"hex": "ae07a1", "flight": "RCH431  ", "r": "07-7183", "t": "C17",
     "lat": 50.11, "lon": 22.02, "alt_baro": 24000, "gs": 412.5, "track": 95.3,
     "squawk": "4521", "seen": 0.4},
    {"hex": "ae4b5c", "flight": "RCH872  ", "r": "10-0223", "t": "C17",
     "lat": 37.62, "lon": 15.31, "alt_baro": 33000, "gs": 455.0, "track": 288.0,
     "squawk": "6710", "seen": 1.1},
    {"hex": "ae6a12", "flight": "RCH590  ", "r": "02-1109", "t": "C17",
     "alt_baro": 35000, "seen": 12.0},
    {"hex": "ae01c3", "flight": "BOLT71  ", "r": "62-3551", "t": "K35R",
     "lat": 56.42, "lon": 17.95, "alt_baro": 28000, "gs": 380.2, "track": 270.0,
     "squawk": "3301", "seen": 0.8},
    {"hex": "ae02f7", "flight": "LAGR224 ", "r": "59-1466", "t": "K35R",
     "lat": 52.88, "lon": 16.40, "alt_baro": 26000, "gs": 360.0, "track": 45.0,
     "seen": 2.5},
    {"hex": "ae09b4", "flight": "JAKE11  ", "r": "64-14846", "t": "R135",
     "lat": 55.21, "lon": 19.48, "alt_baro": 32000, "gs": 330.0, "track": 185.6,
     "seen": 0.2},
    {"hex": "4b1a07", "r": "169009", "t": "P8",
     "lat": 35.91, "lon": 18.24, "alt_baro": 2500, "gs": 250.0, "track": 140.0,
     "seen": 3.0},
    {"hex": "4d03c5", "flight": "NATO03  ", "r": "LX-N90455", "t": "E3TF",
     "lat": 53.12, "lon": 18.64, "alt_baro": 30000, "gs": 320.0, "track": 120.0,
     "squawk": "7612", "seen": 0.6},
    {"hex": "3f6b2c", "flight": "GAF633  ", "r": "54+12", "t": "A400",
     "lat": 59.27, "lon": 24.21, "alt_baro": "ground", "gs": 12.0, "track": 260.0,
     "seen": 5.4},
    {"hex": "48d8a1", "lat": 54.38, "lon": 18.47, "alt_baro": 5000}
  ]
}
''';
