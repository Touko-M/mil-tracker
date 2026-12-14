import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/adsb_lol_aircraft_repository.dart';
import 'data/followed_storage.dart';
import 'data/location_service.dart';
import 'data/photo_repository.dart';
import 'screens/map_screen.dart';
import 'state/aircraft_controller.dart';
import 'widgets/auto_refresh.dart';

void main() {
  // One http.Client for the whole app, shared by both repositories, so
  // connections can be reused.
  runApp(MilTrackerApp(httpClient: http.Client()));
}

class MilTrackerApp extends StatelessWidget {
  const MilTrackerApp({super.key, required this.httpClient});

  final http.Client httpClient;

  @override
  Widget build(BuildContext context) {
    // The providers sit above MaterialApp, so every screen (including pushed
    // routes) can reach them. Tests build their own providers with mock or
    // fake repositories instead; nothing else needs to change.
    return MultiProvider(
      providers: [
        // A plain Provider: the photo repository never changes, so nothing
        // needs to listen to it.
        Provider<LocationService>(
          create: (_) => const GeolocatorLocationService(),
        ),
        Provider<PhotoRepository>(
          create: (_) => PlanespottersPhotoRepository(httpClient),
        ),
        // ChangeNotifierProvider creates the controller once and disposes
        // it when the app closes.
        ChangeNotifierProvider(
          // Restore the followed set and fetch aircraft at the same time;
          // neither waits for the other.
          create: (_) =>
              AircraftController(
                  AdsbLolAircraftRepository(httpClient),
                  followedStorage: const SharedPrefsFollowedStorage(),
                )
                ..restoreFollowed()
                ..load(),
        ),
      ],
      child: MaterialApp(
        title: 'Mil Tracker',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        ),
        home: const AutoRefresh(child: MapScreen()),
      ),
    );
  }
}
