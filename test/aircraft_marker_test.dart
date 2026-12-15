import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/widgets/aircraft_marker.dart';
import 'package:mil_tracker/widgets/category_icon.dart';

void main() {
  Future<void> pumpMarker(WidgetTester tester, String typeCode) =>
      tester.pumpWidget(
        MaterialApp(
          home: AircraftMarker(
            aircraft: Aircraft(
              hex: '3b7b4a',
              typeCode: typeCode,
              sourceType: 'adsb_icao',
            ),
            onTap: () {},
          ),
        ),
      );

  testWidgets('helicopters get a helicopter on the map', (tester) async {
    await pumpMarker(tester, 'EC45');
    expect(find.byType(HelicopterIcon), findsOneWidget);
    expect(find.byIcon(Icons.flight), findsNothing);
  });

  testWidgets('other aircraft get a plane', (tester) async {
    await pumpMarker(tester, 'C17');
    expect(find.byType(HelicopterIcon), findsNothing);
    expect(find.byIcon(Icons.flight), findsOneWidget);
  });
}
