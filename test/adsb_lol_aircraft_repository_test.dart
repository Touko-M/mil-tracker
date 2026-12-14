import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mil_tracker/data/adsb_lol_aircraft_repository.dart';
import 'package:mil_tracker/data/api_config.dart';
import 'package:mil_tracker/data/api_exception.dart';

/// Builds a repository whose HTTP client answers every request with
/// [handler] instead of going to the network.
AdsbLolAircraftRepository repoWith(
  Future<http.Response> Function(http.Request request) handler, {
  Duration timeout = const Duration(seconds: 1),
}) => AdsbLolAircraftRepository(MockClient(handler), timeout: timeout);

/// Matches an [ApiException] (but not a subclass) whose message contains
/// [text].
Matcher apiError(String text) => isA<ApiException>()
    .having((e) => e, 'type', isNot(isA<RateLimitException>()))
    .having((e) => e.message, 'message', contains(text));

void main() {
  test('200 with valid JSON returns the parsed aircraft', () async {
    http.Request? sent;
    final repo = repoWith((request) async {
      sent = request;
      return http.Response(
        '{"now": 1797261198506, "total": 2, '
        '"ac": [{"hex": "AE1F3B", "flight": "72044   ", "t": "EC45"}, '
        '{"hex": "43c6d2", "type": "adsb_icao"}]}',
        200,
      );
    });

    final aircraft = await repo.fetchMilitaryAircraft();

    expect(aircraft.map((a) => a.hex), ['ae1f3b', '43c6d2']);
    expect(aircraft.first.callsign, '72044');
    expect(sent!.url.toString(), 'https://api.adsb.lol/v2/mil');
    expect(sent!.headers['User-Agent'], userAgent);
  });

  test('200 with an empty ac list returns an empty list', () async {
    final repo = repoWith(
      (_) async => http.Response('{"ac": [], "total": 0}', 200),
    );
    expect(await repo.fetchMilitaryAircraft(), isEmpty);
  });

  test('500 becomes a server error', () async {
    final repo = repoWith((_) async => http.Response('oops', 500));
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(apiError('returned an error (500)')),
    );
  });

  test('429 becomes a RateLimitException with Retry-After', () async {
    final repo = repoWith(
      (_) async =>
          http.Response('slow down', 429, headers: {'retry-after': '120'}),
    );
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(
        isA<RateLimitException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 120),
        ),
      ),
    );
  });

  test('429 without Retry-After still works (retryAfter is null)', () async {
    final repo = repoWith((_) async => http.Response('', 429));
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(
        isA<RateLimitException>().having((e) => e.retryAfter, 'retry', null),
      ),
    );
  });

  test('a slow server becomes a timeout error', () async {
    // The response never arrives; the repository's own timeout must fire.
    final repo = repoWith(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(apiError('took too long')),
    );
  });

  test('invalid JSON becomes an invalid-response error', () async {
    final repo = repoWith((_) async => http.Response('<html>', 200));
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(apiError('invalid response')),
    );
  });

  test('a network failure becomes a no-connection error', () async {
    final repo = repoWith(
      (_) async => throw http.ClientException('Failed host lookup'),
    );
    await expectLater(
      repo.fetchMilitaryAircraft(),
      throwsA(apiError('No internet connection')),
    );
  });
}
