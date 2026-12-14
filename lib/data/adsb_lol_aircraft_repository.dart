import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/aircraft.dart';
import 'aircraft_repository.dart';
import 'api_config.dart';
import 'api_exception.dart';

/// Live data from the adsb.lol `/v2/mil` endpoint.
///
/// Free tier without an API key: 500 requests per day per IP address
/// (https://www.adsb.lol/docs/open-data/api/). Over the limit the server
/// answers 429 with a `Retry-After` header.
class AdsbLolAircraftRepository implements AircraftRepository {
  /// The [http.Client] is passed in (not created here) so that tests can
  /// pass a `MockClient` that returns canned responses without a network.
  AdsbLolAircraftRepository(this._client, {this.timeout = requestTimeout});

  final http.Client _client;
  final Duration timeout;

  static final Uri _url = Uri.parse('https://api.adsb.lol/v2/mil');

  @override
  Future<List<Aircraft>> fetchMilitaryAircraft() async {
    final http.Response response;
    try {
      response = await _client
          .get(_url, headers: {'User-Agent': userAgent})
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Try again in a moment.',
      );
    } on http.ClientException {
      // http wraps socket errors (no network, DNS failure, connection
      // refused) in ClientException.
      throw const ApiException(
        'No internet connection. Check your connection and try again.',
      );
    }

    if (response.statusCode == 429) {
      throw RateLimitException(
        'Request limit reached for adsb.lol. Try again later.',
        retryAfter: _parseRetryAfter(response.headers['retry-after']),
      );
    }
    if (response.statusCode != 200) {
      throw ApiException(
        'The aircraft server returned an error (${response.statusCode}). '
        'Try again later.',
      );
    }

    try {
      // Decode the bytes as UTF-8 ourselves: the server sends
      // "application/json" without a charset, and we don't want to depend on
      // how the http package guesses the encoding.
      return parseAircraftResponse(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ApiException('The aircraft server sent an invalid response.');
    }
  }
}

/// `Retry-After` is either a number of seconds or an HTTP date. Only the
/// seconds form is handled; for anything else the caller uses a default wait.
Duration? _parseRetryAfter(String? value) {
  final seconds = int.tryParse(value?.trim() ?? '');
  return seconds == null ? null : Duration(seconds: seconds);
}
