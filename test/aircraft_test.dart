import 'package:flutter_test/flutter_test.dart';
import 'package:mil_tracker/data/aircraft_types.dart';
import 'package:mil_tracker/models/aircraft.dart';

void main() {
  group('Aircraft.fromJson', () {
    test('parses a complete aircraft', () {
      final a = Aircraft.fromJson({
        'hex': 'AE1234',
        'flight': 'RCH431',
        'r': '07-7183',
        't': 'C17',
        'lat': 50.1,
        'lon': 22.0,
        'alt_baro': 24000,
        'gs': 412.3,
        'track': 95.5,
        'squawk': '1234',
        'seen': 1.2,
      });

      expect(a.hex, 'ae1234'); // normalised to lower case
      expect(a.callsign, 'RCH431');
      expect(a.registration, '07-7183');
      expect(a.typeCode, 'C17');
      expect(a.latitude, 50.1);
      expect(a.longitude, 22.0);
      expect(a.altitudeFt, 24000);
      expect(a.onGround, isFalse);
      expect(a.groundSpeedKt, 412.3);
      expect(a.trackDeg, 95.5);
      expect(a.squawk, '1234');
      expect(a.seenSeconds, 1.2);
      expect(a.hasPosition, isTrue);
      expect(a.category, AircraftCategory.transport);
      expect(a.typeName, 'Boeing C-17 Globemaster III');
    });

    test('accepts integers where doubles are expected', () {
      // JSON has no int/double distinction; jsonDecode gives int for "22".
      final a = Aircraft.fromJson({
        'hex': 'ae1',
        'lat': 50,
        'lon': 22,
        'gs': 400,
      });
      expect(a.latitude, 50.0);
      expect(a.longitude, 22.0);
      expect(a.groundSpeedKt, 400.0);
    });

    test('handles an aircraft with only hex', () {
      final a = Aircraft.fromJson({'hex': '48d8a1'});

      expect(a.hex, '48d8a1');
      expect(a.callsign, isNull);
      expect(a.registration, isNull);
      expect(a.typeCode, isNull);
      expect(a.latitude, isNull);
      expect(a.longitude, isNull);
      expect(a.altitudeFt, isNull);
      expect(a.onGround, isFalse);
      expect(a.groundSpeedKt, isNull);
      expect(a.trackDeg, isNull);
      expect(a.squawk, isNull);
      expect(a.seenSeconds, isNull);
      expect(a.hasPosition, isFalse);
      expect(a.displayName, '48D8A1'); // falls back to hex
      expect(a.category, AircraftCategory.other);
      expect(a.typeName, 'Unknown type');
    });

    test('treats wrongly typed values as missing instead of crashing', () {
      final a = Aircraft.fromJson({'hex': 'ae1', 'lat': 'north', 'flight': 42});
      expect(a.latitude, isNull);
      expect(a.callsign, isNull);
    });

    test('handles alt_baro "ground"', () {
      final a = Aircraft.fromJson({'hex': '3f4a21', 'alt_baro': 'ground'});
      expect(a.onGround, isTrue);
      expect(a.altitudeFt, isNull);
    });

    test('trims the callsign and treats a blank one as missing', () {
      expect(
        Aircraft.fromJson({'hex': 'ae1', 'flight': 'RCH431  '}).callsign,
        'RCH431',
      );
      expect(
        Aircraft.fromJson({'hex': 'ae1', 'flight': '        '}).callsign,
        isNull,
      );
    });

    test(
      'unknown type code maps to "other" and keeps the raw code as name',
      () {
        final a = Aircraft.fromJson({'hex': 'ae1', 't': 'ZZZZ'});
        expect(a.category, AircraftCategory.other);
        expect(a.typeName, 'ZZZZ');
      },
    );

    test('throws FormatException when hex is missing', () {
      expect(
        () => Aircraft.fromJson({'flight': 'RCH1'}),
        throwsFormatException,
      );
    });
  });

  group('positionSource', () {
    PositionSource source(Map<String, dynamic> extra) =>
        Aircraft.fromJson({'hex': 'ae1', 'lat': 50.0, 'lon': 20.0, ...extra})
            .positionSource;

    test('follows the agreed rules', () {
      expect(source({'type': 'adsb_icao'}), PositionSource.adsb);
      expect(source({'type': 'adsb_icao_nt'}), PositionSource.adsb);
      expect(source({'type': 'mlat'}), PositionSource.mlat);
      expect(
        source({
          'type': 'adsb_icao',
          'mlat': ['gs', 'lat', 'lon'],
        }),
        PositionSource.mlat,
      );
      expect(source({'type': 'tisb_icao'}), PositionSource.relayed);
      expect(source({'type': 'adsr_icao'}), PositionSource.relayed);
      expect(source({'type': 'something_new'}), PositionSource.unknown);
      expect(source({}), PositionSource.unknown);
    });

    test('no lat/lon means no position, whatever the type says', () {
      final a = Aircraft.fromJson({'hex': 'ae1', 'type': 'adsb_icao_nt'});
      expect(a.positionSource, PositionSource.none);
    });
  });

  test('parses lastPosition and ignores a broken one', () {
    final a = Aircraft.fromJson({
      'hex': 'adfebd',
      'type': 'mode_s',
      'lastPosition': {'lat': 46.5, 'lon': 20.75, 'nic': 0, 'seen_pos': 143.9},
    });
    expect(a.hasPosition, isFalse); // never drawn on the map
    expect(a.lastPosition?.latitude, 46.5);
    expect(a.lastPosition?.longitude, 20.75);
    expect(a.lastPosition?.seenSeconds, 143.9);

    final broken = Aircraft.fromJson({
      'hex': 'ae1',
      'lastPosition': {'lat': 'x'},
    });
    expect(broken.lastPosition, isNull);
  });

  test('fighters, including the real-data code EUFI', () {
    final typhoon = Aircraft.fromJson({'hex': '43c6d2', 't': 'EUFI'});
    expect(typhoon.category, AircraftCategory.fighter);
    expect(typhoon.typeName, 'Eurofighter Typhoon');
    expect(
      Aircraft.fromJson({'hex': 'ae1', 't': 'f35'}).category,
      AircraftCategory.fighter,
    ); // lookup ignores case
  });

  test('new categories and the reassigned types', () {
    AircraftCategory cat(String t) =>
        Aircraft.fromJson({'hex': 'ae1', 't': t}).category;
    expect(cat('TEX2'), AircraftCategory.trainer);
    expect(cat('HAWK'), AircraftCategory.trainer);
    expect(cat('H60'), AircraftCategory.helicopter);
    expect(cat('H47'), AircraftCategory.helicopter);
    expect(cat('BE20'), AircraftCategory.transport);
    expect(cat('A332'), AircraftCategory.transport);
    expect(cat('B762'), AircraftCategory.tanker);
  });

  group('parseAircraftResponse', () {
    test('parses the ac array and skips entries without hex', () {
      const body =
          '{"ac": [{"hex": "ae1"}, {"flight": "NOHEX"}, {"hex": "ae2"}], "now": 1}';
      final list = parseAircraftResponse(body);
      expect(list.map((a) => a.hex), ['ae1', 'ae2']);
    });

    test('skips ground/test transmitters (type TWR)', () {
      // Shapes copied from real TWR entries.
      const body = '''
        {"ac": [
          {"hex": "adf965", "type": "tisb_icao", "t": "TWR", "r": "TWR",
           "flight": "PHXT02  ", "alt_baro": -1000, "gs": 0.7,
           "lat": 33.246, "lon": -112.606},
          {"hex": "400008", "type": "adsb_icao_nt", "t": "TWR", "r": "TWR",
           "flight": "TEST1234"},
          {"hex": "43c6d2", "t": "EUFI"}
        ]}''';
      expect(parseAircraftResponse(body).map((a) => a.hex), ['43c6d2']);
    });

    test('returns an empty list when ac is missing', () {
      expect(parseAircraftResponse('{"now": 1}'), isEmpty);
    });
  });
}
