import 'package:material_ui/material_ui.dart';

import '../models/aircraft.dart';
import 'category_style.dart';

/// The image area at the top of the detail screen.
///
/// Phase 1: a placeholder. Phase 2: fetch a photo from Planespotters by hex
/// and show it here (with this placeholder as the loading/fallback view).
/// Because it is its own widget, the detail screen won't need to change.
class AircraftImage extends StatelessWidget {
  const AircraftImage({super.key, required this.aircraft});

  final Aircraft aircraft;

  @override
  Widget build(BuildContext context) {
    final category = aircraft.category;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.grey.shade300,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, size: 64, color: category.color),
            const SizedBox(height: 8),
            Text(
              'Photo coming soon',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }
}
