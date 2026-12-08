import '../models/aircraft.dart';

/// Where aircraft data comes from.
///
/// The rest of the app only knows this interface, so switching from sample
/// data to the real adsb.lol API in phase 2 means writing one new class
/// (e.g. `AdsbLolAircraftRepository`) and changing one line in `main.dart`.
///
/// `abstract interface class` (Dart 3) is the closest thing to a Rust trait
/// or Kotlin interface: it can be implemented but not extended.
abstract interface class AircraftRepository {
  /// Returns the military aircraft currently broadcasting ADS-B.
  /// Throws on failure; the controller turns that into an error state.
  Future<List<Aircraft>> fetchMilitaryAircraft();
}
