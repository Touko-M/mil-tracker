/// Settings shared by every HTTP request the app makes.
library;

/// Sent as the `User-Agent` header to adsb.lol and Planespotters.
///
/// Planespotters rejects requests (HTTP 403) unless the User-Agent contains a
/// contact URL or email, so this identifies the app *and* where to reach its
/// author. Defined once here so both repositories always agree.
const String userAgent = 'MilTracker/1.0 (+https://github.com/Touko-M)';

/// How long to wait for a response before giving up.
const Duration requestTimeout = Duration(seconds: 10);
