import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'api_exception.dart';

/// One aircraft photo and the credit that must be shown with it.
class AircraftPhoto {
  const AircraftPhoto({
    required this.thumbnailUrl,
    required this.photographer,
    required this.pageUrl,
  });

  /// `thumbnail_large.src`: about 280 px high (width varies per photo).
  final String thumbnailUrl;

  /// `photographer`: shown as "Photo © Name / Planespotters.net".
  final String photographer;

  /// `link`: the photo's page on planespotters.net. The credit links here.
  final String pageUrl;
}

/// Finds a photo for an aircraft. An interface so widget tests can use a
/// fake instead of the network.
abstract interface class PhotoRepository {
  /// Returns the photo, or null if there is none. Throws [ApiException] if
  /// the request fails (the widget then shows the placeholder).
  Future<AircraftPhoto?> findPhoto({required String hex, String? registration});
}

/// Photos from the Planespotters.net public API.
///
/// Lookup order: by hex, then by registration if the hex finds nothing or
/// finds a different aircraft (see [_showsRegistration]).
/// Results are kept in memory per hex, *including* "no photo", so the
/// detail screen doesn't send new requests on every rebuild or refresh.
class PlanespottersPhotoRepository implements PhotoRepository {
  PlanespottersPhotoRepository(this._client, {this.timeout = requestTimeout});

  final http.Client _client;
  final Duration timeout;

  /// hex -> the lookup for it. Storing the Future (not the result) means
  /// that a second call made while the first is still running gets the
  /// same Future instead of starting a second request.
  final Map<String, Future<AircraftPhoto?>> _cache = {};

  @override
  Future<AircraftPhoto?> findPhoto({
    required String hex,
    String? registration,
  }) {
    final cached = _cache[hex];
    if (cached != null) return cached;

    final lookup = _lookUp(hex, registration);
    _cache[hex] = lookup;
    return lookup;
  }

  Future<AircraftPhoto?> _lookUp(String hex, String? registration) async {
    try {
      final byHex = await _get(['hex', hex]);
      if (registration == null) return byHex;
      if (byHex != null && _showsRegistration(byHex, registration)) {
        return byHex;
      }
      return await _get(['reg', registration]);
    } catch (_) {
      // A failed request is *not* remembered, so opening the aircraft
      // again later tries again.
      _cache.remove(hex);
      rethrow;
    }
  }

  /// Whether [photo] is of the aircraft with this [registration].
  ///
  /// Needed because hex codes are reused: for a hex that moved to a new
  /// aircraft, Planespotters may still return the old one (3b7b4a, a French
  /// rescue helicopter, gives a customs helicopter). The API has no
  /// registration field, but the photo link starts with it:
  /// ".../photo/1783292/zk381-royal-air-force-...". Dashes and the like are
  /// ignored, because sources write them differently.
  static bool _showsRegistration(AircraftPhoto photo, String registration) {
    String simplify(String s) =>
        s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
    final segments = Uri.tryParse(photo.pageUrl)?.pathSegments ?? const [];
    return segments.isNotEmpty &&
        simplify(segments.last).startsWith(simplify(registration));
  }

  /// GET /pub/photos/{kind}/{value}. Building the URL from pathSegments
  /// escapes anything not allowed in a path (spaces, "/"). A "+" as in the
  /// German registration "54+12" is allowed in a path and stays as is;
  /// Planespotters finds the photo either way (checked 2026-12-14).
  Future<AircraftPhoto?> _get(List<String> lookup) async {
    final url = Uri(
      scheme: 'https',
      host: 'api.planespotters.net',
      pathSegments: ['pub', 'photos', ...lookup],
    );
    final http.Response response;
    try {
      response = await _client
          .get(url, headers: {'User-Agent': userAgent})
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('Photo request timed out.');
    } on http.ClientException {
      throw const ApiException('No internet connection.');
    }
    if (response.statusCode != 200) {
      throw ApiException('Photo server error (${response.statusCode}).');
    }
    try {
      return parsePhotoResponse(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ApiException('Invalid photo response.');
    }
  }
}

/// Parses `{"photos": [{"thumbnail_large": {"src": ...}, "link": ...,
/// "photographer": ...}, ...]}` (shape checked against the live API on
/// 2026-12-14). "No photo" is `{"photos": []}` with status 200.
///
/// Uses the first photo. A photo without its URL, link or photographer is
/// treated as "no photo": showing it without a proper credit is not an
/// option.
AircraftPhoto? parsePhotoResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Expected a JSON object at the top level');
  }
  final photos = decoded['photos'];
  if (photos is! List || photos.isEmpty) return null;
  final first = photos.first;
  if (first is! Map<String, dynamic>) return null;

  final thumbnail = first['thumbnail_large'];
  final src = thumbnail is Map<String, dynamic> ? thumbnail['src'] : null;
  final link = first['link'];
  final photographer = first['photographer'];
  if (src is! String || link is! String || photographer is! String) {
    return null;
  }
  return AircraftPhoto(
    thumbnailUrl: src,
    photographer: photographer.trim(),
    pageUrl: link,
  );
}
