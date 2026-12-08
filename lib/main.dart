import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/mock_aircraft_repository.dart';
import 'screens/list_screen.dart';
import 'state/aircraft_controller.dart';

void main() {
  runApp(const MilTrackerApp());
}

class MilTrackerApp extends StatelessWidget {
  const MilTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ChangeNotifierProvider creates the controller once, makes it available
    // to every screen below it (including pushed routes, because it sits
    // above MaterialApp's Navigator) and disposes it when the app closes.
    return ChangeNotifierProvider(
      // Phase 2: replace MockAircraftRepository with the real API repository.
      // This is the only line that needs to change.
      create: (_) => AircraftController(const MockAircraftRepository())..load(),
      child: MaterialApp(
        title: 'Mil Tracker',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        ),
        home: const ListScreen(),
      ),
    );
  }
}
