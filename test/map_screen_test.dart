import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/screens/map_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:mil_tracker/widgets/aircraft_marker.dart';
import 'package:provider/provider.dart';

/// Only aircraft without a position: the map has nothing to draw.
class _NoPositionsRepository implements AircraftRepository {
  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async => const [
    Aircraft(hex: 'ae6a12', sourceType: 'mode_s'),
  ];
}

void main() {
  Future<AircraftController> pumpMap(
    WidgetTester tester,
    AircraftRepository repo,
  ) async {
    final controller = AircraftController(repo);
    // runAsync: widget tests run on a fake clock, so the mock's
    // Future.delayed would otherwise never complete.
    await tester.runAsync(controller.load);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(home: MapScreen()),
      ),
    );
    return controller;
  }

  testWidgets('no match: overlay with "Clear filters", which brings the '
      'markers back', (tester) async {
    final controller = await pumpMap(
      tester,
      const MockAircraftRepository(delay: Duration.zero),
    );
    expect(find.byType(AircraftMarker), findsWidgets);

    controller.setSearchQuery('nothing-matches');
    await tester.pump();
    expect(
      find.text('No aircraft on the map match your filters.'),
      findsOneWidget,
    );
    expect(find.byType(AircraftMarker), findsNothing);

    await tester.tap(find.text('Clear filters'));
    await tester.pump();
    expect(
      find.text('No aircraft on the map match your filters.'),
      findsNothing,
    );
    expect(find.byType(AircraftMarker), findsWidgets);
  });

  testWidgets('no positions at all: overlay without a button', (tester) async {
    await pumpMap(tester, _NoPositionsRepository());
    expect(find.textContaining('sending a position'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);
  });

  testWidgets('attribution credits OpenStreetMap and adsb.lol', (tester) async {
    await pumpMap(tester, const MockAircraftRepository(delay: Duration.zero));
    expect(find.text('Map © OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('Aircraft data: adsb.lol (ODbL)'), findsOneWidget);
  });

  testWidgets('a followed aircraft gets the ring marker', (tester) async {
    final controller = await pumpMap(
      tester,
      const MockAircraftRepository(delay: Duration.zero),
    );
    controller.toggleFollow('ae07a1');
    await tester.pump();

    final followedMarkers = tester
        .widgetList<AircraftMarker>(find.byType(AircraftMarker))
        .where((m) => m.followed);
    expect(followedMarkers.single.aircraft.hex, 'ae07a1');
  });
}
