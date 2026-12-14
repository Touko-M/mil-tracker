import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/screens/detail_screen.dart';
import 'package:mil_tracker/screens/list_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:mil_tracker/widgets/auto_refresh.dart';
import 'package:provider/provider.dart';

import 'fakes.dart';

/// Returns whatever list the test puts in [aircraft].
class _ListRepository implements AircraftRepository {
  List<Aircraft> aircraft = [];

  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async => aircraft;
}

void main() {
  late _ListRepository repo;
  late AircraftController controller;

  Future<void> pumpDetail(WidgetTester tester, String hex) async {
    await tester.pumpWidget(
      withFakePhotos(
        ChangeNotifierProvider.value(
          value: controller,
          child: MaterialApp(home: DetailScreen(hex: hex)),
        ),
      ),
    );
  }

  setUp(() async {
    repo = _ListRepository()
      ..aircraft = [
        const Aircraft(
          hex: 'ae07a1',
          callsign: 'RCH431',
          altitudeFt: 24000,
          latitude: 50,
          longitude: 22,
          sourceType: 'adsb_icao',
          seenSeconds: 1,
        ),
      ];
    controller = AircraftController(repo);
    await controller.load();
  });

  testWidgets('updates live values on refresh', (tester) async {
    await pumpDetail(tester, 'ae07a1');
    expect(find.text('24,000 ft'), findsOneWidget);
    expect(find.text('ADS-B'), findsOneWidget);

    repo.aircraft = [
      const Aircraft(hex: 'ae07a1', callsign: 'RCH431', altitudeFt: 26000),
    ];
    await tester.runAsync(controller.refresh);
    await tester.pump();

    expect(find.text('26,000 ft'), findsOneWidget);
    expect(find.text('No position (Mode S only)'), findsOneWidget);
  });

  testWidgets('shows "No longer visible" with the last known values', (
    tester,
  ) async {
    await pumpDetail(tester, 'ae07a1');

    repo.aircraft = []; // the aircraft has disappeared
    await tester.runAsync(controller.refresh);
    await tester.pump();

    expect(find.textContaining('No longer visible'), findsOneWidget);
    expect(find.text('RCH431'), findsWidgets); // still on screen
    expect(find.text('24,000 ft'), findsOneWidget); // last known value

    // Following still works while it is gone.
    await tester.tap(find.byTooltip('Follow'));
    await tester.pump();
    expect(controller.isFollowed('ae07a1'), isTrue);
  });

  testWidgets('shows the last known position when there is one', (
    tester,
  ) async {
    repo.aircraft = [
      const Aircraft(
        hex: '3c4dd2',
        sourceType: 'mode_s',
        lastPosition: (latitude: 54.91, longitude: 13.37, seenSeconds: 120),
      ),
    ];
    await tester.runAsync(controller.load);
    await pumpDetail(tester, '3c4dd2');

    expect(find.text('Last known position'), findsOneWidget);
    expect(find.textContaining('54.910, 13.370, 2 min ago'), findsOneWidget);
  });

  group('bug report: values do not update after a refresh', () {
    Aircraft rch431({required int altitude}) => Aircraft(
      hex: 'ae07a1',
      callsign: 'RCH431',
      typeCode: 'C17',
      altitudeFt: altitude,
      latitude: 50,
      longitude: 22,
      sourceType: 'adsb_icao',
      seenSeconds: 1,
    );

    testWidgets('refresh with a new altitude shows the new altitude', (
      tester,
    ) async {
      repo.aircraft = [rch431(altitude: 24000)];
      await tester.runAsync(controller.load);
      await pumpDetail(tester, 'ae07a1');
      expect(find.text('24,000 ft'), findsOneWidget);

      repo.aircraft = [rch431(altitude: 31000)]; // only the altitude changes
      await tester.runAsync(controller.refresh);
      await tester.pump();

      expect(find.text('31,000 ft'), findsOneWidget);
      expect(find.text('24,000 ft'), findsNothing);
    });

    testWidgets('same, through the real app path: list -> detail, '
        'refreshed by the auto-refresh timer', (tester) async {
      repo.aircraft = [rch431(altitude: 24000)];
      await tester.pumpWidget(
        withFakePhotos(
          ChangeNotifierProvider(
            create: (_) => AircraftController(repo)..load(),
            child: const MaterialApp(
              home: AutoRefresh(
                interval: Duration(seconds: 60),
                child: ListScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('RCH431'));
      await tester.pumpAndSettle();
      expect(find.text('24,000 ft'), findsOneWidget);

      repo.aircraft = [rch431(altitude: 31000)];
      await tester.pump(const Duration(seconds: 60)); // timer fires
      await tester.pump(); // let the refresh finish and rebuild

      expect(find.text('31,000 ft'), findsOneWidget);
      expect(find.text('24,000 ft'), findsNothing);
    });
  });

  group('time values count up without a refresh', () {
    late DateTime now;

    setUp(() async {
      now = DateTime(2026, 12, 14, 12);
      repo.aircraft = [
        const Aircraft(hex: 'ae07a1', callsign: 'RCH431', seenSeconds: 1),
      ];
      controller = AircraftController(repo, clock: () => now);
      await controller.load();
    });

    Future<void> pumpWithClock(WidgetTester tester) => tester.pumpWidget(
      withFakePhotos(
        ChangeNotifierProvider.value(
          value: controller,
          child: MaterialApp(
            home: DetailScreen(hex: 'ae07a1', clock: () => now),
          ),
        ),
      ),
    );

    testWidgets('"Last seen" and "Updated" tick every second', (tester) async {
      await pumpWithClock(tester);
      expect(find.text('1 s ago'), findsOneWidget); // Last seen
      expect(find.text('Updated 0 s ago'), findsOneWidget);

      now = now.add(const Duration(seconds: 30)); // no refresh happens
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('31 s ago'), findsOneWidget);
      expect(find.text('Updated 30 s ago'), findsOneWidget);
    });

    testWidgets('the "No longer visible" banner ticks too', (tester) async {
      await pumpWithClock(tester);
      repo.aircraft = [];
      await tester.runAsync(controller.refresh);
      await tester.pump();
      expect(find.textContaining('last seen 1 s ago'), findsOneWidget);

      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('last seen 2 min ago'), findsOneWidget);
    });
  });
}
