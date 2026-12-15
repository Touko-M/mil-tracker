# Mil Tracker

An Android app that shows military aircraft around the world on a map, almost
live. Student project, TAMK 2026, made with Flutter.

| Map | List |
|---|---|
| <img src="docs/screenshots/map.png" width="270" alt="Map with aircraft markers"> | <img src="docs/screenshots/list.png" width="270" alt="List of aircraft with search and filters"> |

## Features

- **Map:** one marker per aircraft, coloured by category and pointing in the
  direction of flight. Helicopters have their own icon.
- **List:** search by callsign, registration or type code, and filter by
  category. The map uses the same filters.
- **Details:** altitude, speed, track, squawk, position source and a photo if
  one is found.
- **Following:** tap the star on an aircraft to find it later with the
  "Following" filter. Followed aircraft are saved on the phone.
- **Refresh:** every 60 seconds while the app is visible, or by hand.
- **Centre on me:** optional. Location permission is asked for only when the
  button is pressed, and the app works without it.

## What the data does and doesn't show

Positions come from the aircraft's own ADS-B broadcasts or are calculated by
receivers on the ground (MLAT). **This is not radar:** aircraft that don't
broadcast, such as most fighters on operations, don't appear. Aircraft outside
receiver coverage are missing too.

| Source | Used for |
|---|---|
| [adsb.lol](https://www.adsb.lol/docs/open-data/api/) | Aircraft data (ODbL) |
| [Planespotters.net](https://www.planespotters.net/) | Photos, © individual photographers, credited per photo |
| [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) | Map (ODbL) |

No API keys are needed.

## Running the app

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (made
with 3.50.3) and an Android emulator or phone with an internet connection.

```sh
flutter pub get
flutter run
```

Checks:

```sh
flutter analyze
flutter test
```

The automated tests don't use the network; they run on sample data and fake
servers.

## How the code is organised

```
lib/
  main.dart    starts the app and creates the shared objects
  models/      Aircraft, and parsing of the API response
  data/        everything from outside: aircraft API, photos, location, storage
  state/       AircraftController: loaded data, search, filters, following
  screens/     map, list and details
  widgets/     smaller parts shared by the screens
test/          automated tests
```

- **One controller for shared state.** `AircraftController` (a
  `ChangeNotifier`, shared with `provider`) holds the data and filters, so the
  map and the list always agree.
- **Data sources are behind interfaces.** Tests swap the real API, photos and
  location for fakes.
- **Errors are part of the design.** If the first load fails, the app shows an
  error with "Try again". If a later refresh fails, the old data stays and a
  short message explains why.
- **Few requests.** Manual refreshes are limited to one per 10 seconds, and the
  app waits when the server says the request limit is reached.

## Manual tests

Run on 15 December 2026 on an Android emulator (API 37) with live data.

| Test | What was done | Result |
|---|---|---|
| Startup | Cold start | Opened in about 1 s; map with live data |
| Main use case | Found a fighter, followed it, restarted the app, found it with "Following" | Worked end to end |
| Navigation | Map → list → details → back, and map → details from a marker | Worked |
| Data | Compared one aircraft with the adsb.lol API | Same registration, altitude, speed, track and squawk |
| Exceptional situation | Airplane mode: refresh with data shown, then cold start | Message with the old data kept; error screen; "Try again" worked once online |
| Permission | Denied location once, then permanently | Clear message each time; app kept working |

## Known limitations

- Some aircraft have no photo. Hex codes get reused, so a photo is shown only
  if its registration matches. This also hides some correct photos whose
  registration is written differently.
- Types missing from the app's own table show only their code (such as "B737")
  and the category "Other".
- The map has no legend for the marker colours.
- Terms such as "squawk" and "hex" are not explained in the app.
- Markers overlap in busy areas when zoomed out.
- Tested only on Android.
