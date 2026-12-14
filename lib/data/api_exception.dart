/// A failed request, with a [message] that can be shown to the user as is.
///
/// The repository turns low-level errors (socket errors, timeouts, bad status
/// codes, broken JSON) into this one type, so the controller and the UI never
/// have to inspect exception classes or match on error strings.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => 'ApiException: $message';
}

/// HTTP 429: we have used up the API's request quota.
///
/// A separate type because the controller must react differently: it stops
/// refreshing until [retryAfter] has passed instead of trying again at once.
class RateLimitException extends ApiException {
  const RateLimitException(super.message, {this.retryAfter});

  /// From the `Retry-After` header; null if the server didn't send one.
  final Duration? retryAfter;
}
