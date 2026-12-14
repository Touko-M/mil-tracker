import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/adsb_lol_aircraft_repository.dart';
import 'screens/map_screen.dart';
import 'state/aircraft_controller.dart';
import 'widgets/auto_refresh.dart';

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
      // Real API. Tests still use MockAircraftRepository instead; swapping
      // the repository is the only change needed. One http.Client is shared
      // for the app's lifetime so connections can be reused.
      create: (_) =>
          AircraftController(AdsbLolAircraftRepository(http.Client()))..load(),
      child: MaterialApp(
        title: 'Mil Tracker',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        ),
        home: const AutoRefresh(child: MapScreen()),
      ),
    );
  }
}
