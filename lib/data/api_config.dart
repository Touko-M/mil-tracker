/// Settings shared by every HTTP request the app makes.
library;

/// Sent as the `User-Agent` header to adsb.lol and Planespotters.
///
/// Planespotters rejects requests (HTTP 403) unless the User-Agent contains a
/// contact URL or email, so this identifies the app *and* where to reach its
/// author. Defined once here so both repositories always agree.
const String userAgent = 'MilTracker/1.0 (+https://github.com/Touko-M)';

/// How long to wait for a response before giving up.
///
/// 20 s, not 10 s: measured on 2026-12-14, adsb.lol usually answers in
/// 0.3 s but now and then takes 8-16 s before sending anything. With 10 s
/// those requests timed out and refreshes failed every few minutes. A long
/// wait is harmless during a refresh because the old data stays visible.
const Duration requestTimeout = Duration(seconds: 20);
