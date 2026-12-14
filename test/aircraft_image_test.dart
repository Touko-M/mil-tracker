import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/api_exception.dart';
import 'package:mil_tracker/data/photo_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/widgets/aircraft_image.dart';
import 'package:provider/provider.dart';

import 'fakes.dart';

void main() {
  Future<void> pumpImage(WidgetTester tester, PhotoRepository repo) async {
    await tester.pumpWidget(
      Provider<PhotoRepository>.value(
        value: repo,
        child: const MaterialApp(
          home: Scaffold(
            body: AircraftImage(aircraft: Aircraft(hex: 'ae1')),
          ),
        ),
      ),
    );
  }

  testWidgets('shows a loading placeholder, then the photo and credit', (
    tester,
  ) async {
    await pumpImage(
      tester,
      FakePhotoRepository(
        photo: const AircraftPhoto(
          thumbnailUrl: 'https://example.invalid/photo.jpg',
          photographer: 'Noa Gwilym',
          pageUrl: 'https://www.planespotters.net/photo/1783292',
        ),
      ),
    );
    expect(find.text('Loading photo…'), findsOneWidget);

    await tester.pump(); // the fake's Future completes
    expect(find.text('Photo © Noa Gwilym / Planespotters.net'), findsOneWidget);
  });

  testWidgets('no photo -> placeholder without a credit', (tester) async {
    await pumpImage(tester, FakePhotoRepository());
    await tester.pump();
    expect(find.text('No photo available'), findsOneWidget);
    expect(find.textContaining('Planespotters'), findsNothing);
  });

  testWidgets('failed request -> placeholder, no crash', (tester) async {
    await pumpImage(
      tester,
      FakePhotoRepository(error: const ApiException('No internet')),
    );
    await tester.pump();
    expect(find.text('No photo available'), findsOneWidget);
  });
}
