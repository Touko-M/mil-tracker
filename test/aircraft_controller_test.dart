import 'package:flutter_test/flutter_test.dart';
import 'package:mil_tracker/data/aircraft_repository.dart';
import 'package:mil_tracker/data/aircraft_types.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';
import 'package:mil_tracker/models/aircraft.dart';
import 'package:mil_tracker/state/aircraft_controller.dart';

class _FailingRepository implements AircraftRepository {
  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async =>
      throw Exception('offline');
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
    expect(controller.filteredAircraft, hasLength(10));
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
    expect(controller.filteredAircraft, hasLength(10));
    expect(controller.isFollowed('ae01c3'), isTrue); // following survives
  });

  test('a failing repository leads to LoadFailed, not an exception', () async {
    final failing = AircraftController(_FailingRepository());
    await failing.load();
    expect(failing.state, isA<LoadFailed>());
    expect(failing.filteredAircraft, isEmpty);
  });
}
