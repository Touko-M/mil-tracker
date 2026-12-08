import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/screens/list_screen.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';
import 'package:provider/provider.dart';

void main() {
  Future<void> pumpListScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AircraftController(
          const MockAircraftRepository(delay: Duration(milliseconds: 10)),
        )..load(),
        child: const MaterialApp(home: ListScreen()),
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
}
