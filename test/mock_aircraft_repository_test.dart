import 'package:flutter_test/flutter_test.dart';
import 'package:mil_tracker/data/mock_aircraft_repository.dart';

void main() {
  test('sample data parses and contains the intended edge cases', () async {
    const repo = MockAircraftRepository(delay: Duration.zero);
    final aircraft = await repo.fetchMilitaryAircraft();

    expect(aircraft, hasLength(10));
    expect(aircraft.where((a) => a.callsign == null), isNotEmpty);
    expect(aircraft.where((a) => a.onGround), isNotEmpty);
    expect(aircraft.where((a) => !a.hasPosition), isNotEmpty);
  });
}
