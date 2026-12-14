import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// The result of asking for the user's location. Every way it can go wrong
/// is its own type, so the map screen must handle each one (the `switch`
/// won't compile otherwise) and none of them can crash the app.
sealed class LocationResult {
  const LocationResult();
}

final class LocationFound extends LocationResult {
  const LocationFound(this.position);
  final LatLng position;
}

/// The user said no this time. Asking again later shows the dialog again.
final class LocationDenied extends LocationResult {
  const LocationDenied();
}

/// The user said no permanently ("Don't allow" twice on Android). The
/// dialog will not appear again; only the app settings can change it.
final class LocationDeniedForever extends LocationResult {
  const LocationDeniedForever();
}

/// Location is switched off for the whole phone.
final class LocationServiceOff extends LocationResult {
  const LocationServiceOff();
}

/// Permission is fine but no position could be found (e.g. timeout).
final class LocationUnavailable extends LocationResult {
  const LocationUnavailable();
}

/// Access to the device location. An interface so widget tests can use a
/// fake that "denies" without a real permission dialog.
abstract interface class LocationService {
  /// Asks for permission if needed (this shows the system dialog), then
  /// gets the current position. Never throws.
  Future<LocationResult> currentLocation();

  /// Opens this app's page in the system settings.
  Future<void> openAppSettings();

  /// Opens the phone's location settings.
  Future<void> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LocationResult> currentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationServiceOff();
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Only here, after the user pressed the button, does the
        // permission dialog appear.
        permission = await Geolocator.requestPermission();
      }
      switch (permission) {
        case LocationPermission.denied:
          return const LocationDenied();
        case LocationPermission.deniedForever:
          return const LocationDeniedForever();
        case LocationPermission.whileInUse ||
            LocationPermission.always ||
            LocationPermission.unableToDetermine:
          break; // go on and try to get the position
      }

      final position = await Geolocator.getCurrentPosition(
        // "medium" is plenty for centring a map of whole countries and
        // uses less battery than GPS-level accuracy.
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return LocationFound(LatLng(position.latitude, position.longitude));
    } on TimeoutException {
      // No fresh fix in time: an older known position is still useful.
      final last = await _lastKnownOrNull();
      return last == null ? const LocationUnavailable() : LocationFound(last);
    } catch (e) {
      // Anything else from the platform (e.g. permission revoked mid-way):
      // report "unavailable" rather than crash.
      return const LocationUnavailable();
    }
  }

  Future<LatLng?> _lastKnownOrNull() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      return p == null ? null : LatLng(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
