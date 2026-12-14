import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/screens/detail_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:provider/provider.dart';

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
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(home: DetailScreen(hex: hex)),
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
}
