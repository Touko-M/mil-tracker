import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/data/api_exception.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/screens/list_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:provider/provider.dart';

import 'fakes.dart';

/// Succeeds once (sample data), then fails like a phone in airplane mode.
class _OfflineAfterFirstLoad implements AircraftRepository {
  bool _loaded = false;

  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async {
    if (_loaded) {
      throw const ApiException('No internet connection.');
    }
    _loaded = true;
    return const MockAircraftRepository(delay: Duration.zero)
        .fetchMilitaryAircraft();
  }
}

void main() {
  Future<void> pumpListScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      withFakePhotos(
        ChangeNotifierProvider(
          create: (_) => AircraftController(
            const MockAircraftRepository(delay: Duration(milliseconds: 10)),
          )..load(),
          child: const MaterialApp(home: ListScreen()),
        ),
      ),
    );
  }

  testWidgets('shows a spinner, then the aircraft', (tester) async {
    await pumpListScreen(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle(); // let the mock delay finish
    expect(find.text('RCH431'), findsOneWidget);
    expect(find.text('Boeing C-17 Globemaster III'), findsWidgets);
  });

  testWidgets('search with no match shows empty state; clear restores list', (
    tester,
  ) async {
    await pumpListScreen(tester);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nothing-matches');
    await tester.pump();
    expect(find.text('No aircraft match your filters.'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pump();
    expect(find.text('RCH431'), findsOneWidget);
    // The text field was cleared too, not just the controller's query.
    expect(find.text('nothing-matches'), findsNothing);
  });

  testWidgets('"Following" with nothing to show explains why', (tester) async {
    await pumpListScreen(tester);
    await tester.pumpAndSettle();
    final controller = tester
        .element(find.byType(ListScreen))
        .read<AircraftController>();

    await tester.tap(find.text('Following'));
    await tester.pump();
    expect(find.textContaining('tap the star to follow it'), findsOneWidget);

    controller.toggleFollow('ffffff'); // followed, but not in the data
    await tester.pump();
    expect(
      find.text('None of the aircraft you follow are broadcasting right now.'),
      findsOneWidget,
    );
  });

  testWidgets('tapping a row opens details; star toggles following', (
    tester,
  ) async {
    await pumpListScreen(tester);
    await tester.pumpAndSettle();

    // The test screen is small and ListView.builder only builds visible
    // rows, so narrow the list first (search by type code).
    await tester.enterText(find.byType(TextField), 'p8');
    await tester.pump();
    await tester.tap(find.text('4B1A07')); // P-8 without a callsign
    await tester.pumpAndSettle();
    expect(find.text('No photo available'), findsOneWidget); // fake: none
    expect(find.text('–'), findsWidgets); // missing squawk shown as a dash

    expect(find.byIcon(Icons.star_border), findsOneWidget);
    await tester.tap(find.byTooltip('Follow'));
    await tester.pump();
    expect(find.byIcon(Icons.star_border), findsNothing);

    // Back on the list, the "Following" filter now shows just that aircraft.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Following'));
    await tester.pump();
    expect(find.text('4B1A07'), findsOneWidget);
    expect(find.text('RCH431'), findsNothing);
  });

  testWidgets('failed pull-to-refresh keeps the list and shows a SnackBar', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 14, 12);
    await tester.pumpWidget(
      withFakePhotos(
        ChangeNotifierProvider(
          create: (_) =>
              AircraftController(_OfflineAfterFirstLoad(), clock: () => now)
                ..load(),
          child: const MaterialApp(home: ListScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Get past the 10 s manual-refresh throttle that started with the load.
    now = now.add(const Duration(seconds: 11));

    await tester.fling(find.text('RCH431'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.textContaining("Couldn't update"), findsOneWidget);
    expect(find.textContaining('No internet connection.'), findsOneWidget);
    expect(find.text('RCH431'), findsOneWidget); // old data still shown
  });

  testWidgets('pull-to-refresh within 10 s says "Already up to date"', (
    tester,
  ) async {
    await pumpListScreen(tester);
    await tester.pumpAndSettle(); // the first load was the last request

    await tester.fling(find.text('RCH431'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.textContaining('Already up to date (updated'), findsOneWidget);
    expect(find.textContaining("Couldn't update"), findsNothing);
  });
}
