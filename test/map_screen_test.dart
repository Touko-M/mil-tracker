import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/data/location_service.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/screens/map_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:mil_tracker/widgets/aircraft_marker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import 'fakes.dart';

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
    AircraftRepository repo, {
    LocationService? location,
  }) async {
    final controller = AircraftController(repo);
    // runAsync: widget tests run on a fake clock, so the mock's
    // Future.delayed would otherwise never complete.
    await tester.runAsync(controller.load);
    await tester.pumpWidget(
      Provider<LocationService>.value(
        value: location ?? FakeLocationService(const LocationUnavailable()),
        child: ChangeNotifierProvider.value(
          value: controller,
          child: const MaterialApp(home: MapScreen()),
        ),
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

  testWidgets('app bar shows the app name and the data age', (tester) async {
    await pumpMap(tester, const MockAircraftRepository(delay: Duration.zero));
    expect(find.text('Mil Tracker'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^Military aircraft · Updated \d+ s ago$')),
      findsOneWidget,
    );
  });

  testWidgets('About shows the real version, the sources and licenses', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Mil Tracker',
      packageName: 'fi.tamk.mil_tracker',
      version: '9.8.7',
      buildNumber: '6',
      buildSignature: '',
    );
    await pumpMap(tester, const MockAircraftRepository(delay: Duration.zero));
    await tester.tap(find.byTooltip('About'));
    await tester.pump(); // the version arrives
    await tester.pump(const Duration(seconds: 1)); // the dialog opens

    expect(find.text('Version 9.8.7 (6)'), findsOneWidget);
    expect(find.textContaining('This is not radar'), findsOneWidget);
    expect(find.text('adsb.lol'), findsOneWidget);
    expect(find.text('Planespotters.net'), findsOneWidget);
    expect(find.text('OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('Student project, TAMK 2026'), findsOneWidget);
    expect(find.text('View licenses'), findsOneWidget);
  });

  testWidgets('active filters can be cleared from the count chip', (
    tester,
  ) async {
    final controller = await pumpMap(
      tester,
      const MockAircraftRepository(delay: Duration.zero),
    );
    final total = controller.allAircraft.where((a) => a.hasPosition).length;
    expect(find.text('$total'), findsOneWidget);
    expect(find.byTooltip('Clear filters'), findsNothing);

    controller.setSearchQuery('RCH431');
    await tester.pump();
    expect(find.text('1 / $total'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear filters'));
    await tester.pump();
    expect(controller.hasActiveFilters, isFalse);
    expect(find.text('$total'), findsOneWidget);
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

  group('Centre on me', () {
    const sample = MockAircraftRepository(delay: Duration.zero);

    testWidgets('denied: clear message, map keeps working', (tester) async {
      final location = FakeLocationService(const LocationDenied());
      await pumpMap(tester, sample, location: location);
      final markersBefore = find.byType(AircraftMarker).evaluate().length;

      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pump(); // the fake answers
      await tester.pump(); // the SnackBar starts showing

      expect(location.requests, 1);
      expect(find.textContaining('Location permission denied'), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);
      expect(find.byTooltip('Your location'), findsNothing);
      // Nothing else broke: same markers, button usable again.
      expect(find.byType(AircraftMarker).evaluate().length, markersBefore);
      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pump();
      expect(location.requests, 2);
    });

    testWidgets('denied forever: "Open settings" opens the app settings', (
      tester,
    ) async {
      final location = FakeLocationService(const LocationDeniedForever());
      await pumpMap(tester, sample, location: location);

      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('blocked for this app'), findsOneWidget);

      // Let the SnackBar finish sliding in before tapping its button.
      // (pumpAndSettle would never settle: "Updated X s ago" ticks.)
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      expect(location.openedAppSettings, isTrue);
    });

    testWidgets('the message with a button goes away by itself', (
      tester,
    ) async {
      await pumpMap(
        tester,
        sample,
        location: FakeLocationService(const LocationDeniedForever()),
      );
      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pump(); // the fake answers
      await tester.pump(const Duration(seconds: 1)); // slides in
      expect(find.text('Open settings'), findsOneWidget);

      await tester.pump(const Duration(seconds: 9));
      await tester.pump(const Duration(seconds: 1)); // slides out
      expect(find.text('Open settings'), findsNothing);
    });

    testWidgets('found: shows the user dot', (tester) async {
      await pumpMap(
        tester,
        sample,
        location: FakeLocationService(const LocationFound(LatLng(61.5, 23.8))),
      );

      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pump();

      expect(find.byTooltip('Your location'), findsOneWidget);
    });
  });
}
