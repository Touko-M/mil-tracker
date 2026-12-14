import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/data/aircraft_types.dart';
import 'package:mil_tracker/data/api_exception.dart';
import 'package:mil_tracker/data/followed_storage.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';

class _FailingRepository implements AircraftRepository {
  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async =>
      throw const ApiException('No internet connection.');
}

void main() {
  late AircraftController controller;

  setUp(() async {
    controller = AircraftController(
      const MockAircraftRepository(delay: Duration.zero),
    );
    await controller.load();
  });

  test('loads into the Loaded state', () {
    expect(controller.state, isA<Loaded>());
    expect(controller.filteredAircraft, hasLength(12));
  });

  test(
    'search is case-insensitive, trimmed and checks callsign, reg, type',
    () {
      controller.setSearchQuery('  rch ');
      expect(controller.filteredAircraft, hasLength(3));

      controller.setSearchQuery('lx-n90455'); // registration
      expect(controller.filteredAircraft.single.hex, '4d03c5');

      controller.setSearchQuery('k35r'); // type code
      expect(controller.filteredAircraft, hasLength(2));
    },
  );

  test('category filter and following filter combine', () {
    controller.toggleCategory(AircraftCategory.tanker);
    expect(controller.filteredAircraft, hasLength(2));

    controller.toggleFollow('ae01c3');
    controller.setFollowingOnly(true);
    expect(controller.filteredAircraft.single.hex, 'ae01c3');

    controller.clearFilters();
    expect(controller.hasActiveFilters, isFalse);
    expect(controller.filteredAircraft, hasLength(12));
    expect(controller.isFollowed('ae01c3'), isTrue); // following survives
  });

  test('a failing repository leads to LoadFailed, not an exception', () async {
    final failing = AircraftController(_FailingRepository());
    await failing.load();
    expect(failing.state, isA<LoadFailed>());
    expect((failing.state as LoadFailed).message, 'No internet connection.');
    expect(failing.filteredAircraft, isEmpty);
  });

  group('refresh', refreshTests);
  group('followed aircraft are persisted', followedTests);
}

/// A repository whose next answer each test decides, and which counts calls.
class _ScriptedRepository implements AircraftRepository {
  int calls = 0;

  /// What the next fetch does. Defaults to one aircraft.
  Future<List<Aircraft>> Function() next = () async => [
    const Aircraft(hex: 'aaaaaa'),
  ];

  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() {
    calls++;
    return next();
  }
}

Matcher failedWith(String message) =>
    isA<RefreshFailed>().having((f) => f.message, 'message', message);

void refreshTests() {
  late _ScriptedRepository repo;
  late DateTime now;
  late AircraftController controller;

  setUp(() async {
    repo = _ScriptedRepository();
    now = DateTime(2026, 12, 14, 12);
    // The fake clock: tests move time forward by changing `now`.
    controller = AircraftController(repo, clock: () => now);
    await controller.load();
  });

  test('refresh replaces the data and the update time', () async {
    repo.next = () async => [
      const Aircraft(hex: 'bbbbbb'),
      const Aircraft(hex: 'cccccc'),
    ];
    now = now.add(const Duration(minutes: 1));

    expect(await controller.refresh(), isA<RefreshDone>());
    expect(controller.allAircraft, hasLength(2));
    expect(controller.lastUpdated, now);
  });

  test('a failed refresh keeps the old data and returns a message', () async {
    final before = controller.lastUpdated;
    repo.next = () async => throw const ApiException('No internet connection.');

    final outcome = await controller.refresh();

    expect(
      outcome,
      isA<RefreshFailed>().having(
        (f) => f.message,
        'message',
        'No internet connection.',
      ),
    );
    expect(controller.state, isA<Loaded>()); // not LoadFailed
    expect(controller.allAircraft.single.hex, 'aaaaaa');
    expect(controller.lastUpdated, before);
  });

  test('two refreshes at the same time send only one request', () async {
    final response = Completer<List<Aircraft>>();
    repo.next = () => response.future;
    final callsBefore = repo.calls;

    final first = controller.refresh();
    final second = controller.refresh(); // while the first is in flight
    expect(controller.isRefreshing, isTrue);
    response.complete(const [Aircraft(hex: 'dddddd')]);
    await Future.wait([first, second]);

    expect(repo.calls, callsBefore + 1);
    expect(controller.isRefreshing, isFalse);
  });

  test('manual refresh within 10 s of the last request does nothing', () async {
    final callsBefore = repo.calls;

    now = now.add(const Duration(seconds: 5));
    expect(await controller.refresh(manual: true), isA<RefreshTooSoon>());
    expect(repo.calls, callsBefore);

    now = now.add(const Duration(seconds: 5)); // 10 s since load
    await controller.refresh(manual: true);
    expect(repo.calls, callsBefore + 1);
  });

  test('after a 429 no refresh is sent until Retry-After has passed', () async {
    repo.next = () async => throw const RateLimitException(
      'Request limit reached.',
      retryAfter: Duration(seconds: 120),
    );
    expect(await controller.refresh(), failedWith('Request limit reached.'));
    final callsAfter429 = repo.calls;
    repo.next = () async => [const Aircraft(hex: 'eeeeee')];

    now = now.add(const Duration(seconds: 60));
    // automatic: silent skip
    expect(await controller.refresh(), isA<RefreshDone>());
    expect(
      await controller.refresh(manual: true),
      failedWith('Request limit reached. Try again in 61 s.'),
    );
    expect(repo.calls, callsAfter429);

    now = now.add(const Duration(seconds: 60)); // Retry-After over
    expect(await controller.refresh(), isA<RefreshDone>());
    expect(repo.calls, callsAfter429 + 1);
    expect(controller.allAircraft.single.hex, 'eeeeee');
  });

  test('refresh does nothing before the first successful load', () async {
    final failing = AircraftController(_FailingRepository());
    await failing.load();
    expect(await failing.refresh(manual: true), isA<RefreshDone>());
    expect(failing.state, isA<LoadFailed>());
  });
}

void followedTests() {
  AircraftController newController() => AircraftController(
    const MockAircraftRepository(delay: Duration.zero),
    followedStorage: const SharedPrefsFollowedStorage(),
  );

  test('restoreFollowed loads the saved set', () async {
    // Pretend a previous session saved two aircraft.
    SharedPreferences.setMockInitialValues({
      'followed_hexes': ['ae01c3', '4b1a07'],
    });
    final controller = newController();

    await controller.restoreFollowed();
    await controller.load();

    expect(controller.isFollowed('ae01c3'), isTrue);
    expect(controller.isFollowed('4b1a07'), isTrue);
    expect(controller.isFollowed('ae07a1'), isFalse);
    // The "Following" filter works with the restored set.
    controller.setFollowingOnly(true);
    expect(controller.filteredAircraft.map((a) => a.hex).toSet(), {
      'ae01c3',
      '4b1a07',
    });
  });

  test(
    'toggleFollow saves; a new controller (= app restart) reads it back',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = newController();
      await first.restoreFollowed();

      first.toggleFollow('ae01c3');
      first.toggleFollow('ae09b4');
      first.toggleFollow('ae01c3'); // unfollow again
      await pumpEventQueue(); // let the background saves finish

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('followed_hexes'), ['ae09b4']);

      final afterRestart = newController();
      await afterRestart.restoreFollowed();
      expect(afterRestart.isFollowed('ae09b4'), isTrue);
      expect(afterRestart.isFollowed('ae01c3'), isFalse);
    },
  );

  test('no saved data -> nothing followed, no crash', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = newController();
    await controller.restoreFollowed();
    expect(controller.isFollowed('ae01c3'), isFalse);
  });
}
