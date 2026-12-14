import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/location_service.dart';
import 'package:mil_tracker/data/photo_repository.dart';
import 'package:provider/provider.dart';

/// Photo repository for widget tests: no network. Returns [photo], or
/// throws [error] if it is set.
class FakePhotoRepository implements PhotoRepository {
  FakePhotoRepository({this.photo, this.error});

  final AircraftPhoto? photo;
  final Exception? error;

  @override
  Future<AircraftPhoto?> findPhoto({
    required String hex,
    String? registration,
  }) async {
    if (error case final error?) throw error;
    return photo;
  }
}

/// Wraps [child] in a provider for a [FakePhotoRepository], for widget
/// tests that show the detail screen (its image needs a PhotoRepository).
Widget withFakePhotos(Widget child) =>
    Provider<PhotoRepository>.value(value: FakePhotoRepository(), child: child);

/// Location service for widget tests: answers with [result] and records
/// which settings pages the app tried to open. No real permission dialog.
class FakeLocationService implements LocationService {
  FakeLocationService(this.result);

  final LocationResult result;
  int requests = 0;
  bool openedAppSettings = false;
  bool openedLocationSettings = false;

  @override
  Future<LocationResult> currentLocation() async {
    requests++;
    return result;
  }

  @override
  Future<void> openAppSettings() async => openedAppSettings = true;

  @override
  Future<void> openLocationSettings() async => openedLocationSettings = true;
}
