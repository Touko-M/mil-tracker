import 'package:material_ui/material_ui.dart';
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
